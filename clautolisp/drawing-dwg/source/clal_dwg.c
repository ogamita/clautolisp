/* clal_dwg.c — a thin in-process bridge between clautolisp and the
 * vendored GNU libredwg (clautolisp/third-party/libredwg), Phase 17e.
 *
 * Rather than bind libredwg's large Dwg_Data object model in CFFI, we
 * expose two trivial (int, path, path) entry points that do the
 * DWG<->DXF conversion in C — where the Bit_Chain / Dwg_Data struct
 * layouts are known from libredwg's own headers — and let the Lisp
 * side use its Phase-17c DXF codec as the interchange. This keeps the
 * CFFI surface tiny and robust across libredwg releases, stays
 * in-process (no subprocess), and links our self-built libredwg.
 *
 * clal_dwg_to_dxf: read a DWG, emit DXF (libredwg's writer).
 * clal_dxf_to_dwg: read a DXF, emit a DWG (libredwg's writer).
 *
 * Return value: libredwg's error code (0 = success; >=
 * DWG_ERR_CRITICAL means the conversion failed). -1 on a file-open
 * failure in the shim itself.
 */

#include <stdio.h>
#include <string.h>
#include "dwg.h"
#include "../../third-party/libredwg/src/bits.h"   /* Bit_Chain */

/* dwg_write_dxf is exported by libredwg but declared in the private
 * src/out_dxf.h; declare it here to avoid pulling that header in. */
extern int dwg_write_dxf (Bit_Chain *dat, Dwg_Data *dwg);

/* The end of the name of an anonymous block of letters, as "*D" of "*D1", or
 * of "*Paper_Space" of "*Paper_Space0", where only a number follows; 0 for
 * another name. STEP is 2 for a name in UTF-16, else 1. */
static size_t
numbered_name (const unsigned char *name, size_t step)
{
  size_t i, end;

  for (i = 0; name[i * step]; i++)
    ;
  end = i;
  while (end > 0 && name[(end - 1) * step] >= '0' && name[(end - 1) * step] <= '9')
    end--;
  if (end == i || end < 2)
    return 0;
  if (end == 2)
    return end;
  if (end == 12)
    {
      const char *paper = "*PAPER_SPACE";
      for (i = 0; i < end; i++)
        if ((name[i * step] & ~0x20) != (paper[i] & ~0x20))
          return 0;
      return end;
    }
  return 0;
}

/* What the DXF reader of LibreDWG 0.15 leaves for AutoCAD to complain of:
 * the four factors of the units in the header, which are always the same,
 * the number in the name of an anonymous block, which a DWG has in the BLOCK
 * only and not in the BLOCK_HEADER, and the way a SPLINE is made, without
 * which AutoCAD misreads it from the format of 2013 on and refuses the
 * whole file: by its fit points (splineflags 9) or by its control points
 * (knotparam 15). Likewise a solid, region or body says that nothing follows
 * its data, as those of dwg_add_BOX do, and a HATCH names its boundary by an
 * absolute handle. */
static void
complete_dwg (Dwg_Data *dwg)
{
  BITCODE_BL i;

  if (dwg->header_vars.unit1_ratio == 0.0)
    {
      dwg->header_vars.unit1_ratio = 412148564080.0;
      dwg->header_vars.unit2_ratio = 1.0;
      dwg->header_vars.unit3_ratio = 1.0;
      dwg->header_vars.unit4_ratio = 1.0;
    }
  for (i = 0; i < dwg->num_objects; i++)
    {
      Dwg_Object *obj = &dwg->object[i];
      Dwg_Object_BLOCK_HEADER *header;
      unsigned char *name;
      size_t step, end;

      if (obj->fixedtype == DWG_TYPE_SPLINE && obj->tio.entity)
        {
          Dwg_Entity_SPLINE *spline = obj->tio.entity->tio.SPLINE;
          if (spline && !spline->splineflags && !spline->knotparam)
            {
              if (spline->scenario == 2)
                spline->splineflags = 9;
              else
                spline->knotparam = 15;
            }
          continue;
        }
      if ((obj->fixedtype == DWG_TYPE__3DSOLID
           || obj->fixedtype == DWG_TYPE_REGION
           || obj->fixedtype == DWG_TYPE_BODY)
          && obj->tio.entity)
        {
          /* the three have the same fields */
          Dwg_Entity_3DSOLID *solid = obj->tio.entity->tio._3DSOLID;
          if (solid && !solid->acis_empty && !solid->wireframe_data_present)
            {
              solid->wireframe_data_present = 1;
              solid->point_present = 1;
              solid->isolines = 4;
              /* with no wires and no silhouettes; without it AutoCAD refuses
               * the file */
              solid->isoline_present = 1;
              solid->acis_empty_bit = 1;
            }
          continue;
        }
      if (obj->fixedtype == DWG_TYPE_HATCH && obj->tio.entity)
        {
          Dwg_Entity_HATCH *hatch = obj->tio.entity->tio.HATCH;
          BITCODE_BL p, h;
          for (p = 0; hatch && hatch->paths && p < hatch->num_paths; p++)
            for (h = 0; hatch->paths[p].boundary_handles
                        && h < hatch->paths[p].num_boundary_handles;
                 h++)
              {
                BITCODE_H ref = hatch->paths[p].boundary_handles[h];
                if (ref && ref->handleref.code > 6 && ref->absolute_ref)
                  {
                    unsigned long long v = (unsigned long long)ref->absolute_ref;
                    ref->handleref.code = 4;
                    ref->handleref.value = ref->absolute_ref;
                    for (ref->handleref.size = 0; v; v >>= 8)
                      ref->handleref.size++;
                  }
              }
          continue;
        }
      if (obj->fixedtype != DWG_TYPE_BLOCK_HEADER || !obj->tio.object)
        continue;
      header = obj->tio.object->tio.BLOCK_HEADER;
      name = header ? (unsigned char *)header->name : NULL;
      if (!name || name[0] != '*')
        continue;
      step = name[1] == 0 ? 2 : 1;
      end = numbered_name (name, step);
      if (!end)
        continue;
      name[end * step] = 0;
      name[end * step + step - 1] = 0;
      if (end == 2)
        header->anonymous = 1;
    }
}

int
clal_dwg_to_dxf (const char *dwg_path, const char *dxf_path)
{
  Dwg_Data dwg;
  Bit_Chain dat;
  int error;

  memset (&dwg, 0, sizeof (dwg));
  memset (&dat, 0, sizeof (dat));

  error = dwg_read_file (dwg_path, &dwg);
  if (error >= DWG_ERR_CRITICAL)
    {
      dwg_free (&dwg);
      return error;
    }

  dat.version = dwg.header.version;
  dat.from_version = dwg.header.from_version;
  dat.opts = dwg.opts;
  dat.fh = fopen (dxf_path, "wb");
  if (!dat.fh)
    {
      dwg_free (&dwg);
      return -1;
    }

  error = dwg_write_dxf (&dat, &dwg);

  fclose (dat.fh);
  dwg_free (&dwg);
  return error;
}

int
clal_dxf_to_dwg (const char *dxf_path, const char *dwg_path)
{
  Dwg_Data dwg;
  int error;

  memset (&dwg, 0, sizeof (dwg));

  error = dxf_read_file (dxf_path, &dwg);
  if (error >= DWG_ERR_CRITICAL)
    {
      dwg_free (&dwg);
      return error;
    }

  complete_dwg (&dwg);
  error = dwg_write_file (dwg_path, &dwg);

  dwg_free (&dwg);
  return error;
}
