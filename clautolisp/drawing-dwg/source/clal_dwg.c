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
#include <stdlib.h>
#include <string.h>
#include "dwg.h"
#include "dwg_api.h"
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

/* ---- Tables ------------------------------------------------------------
 *
 * The DXF reader of LibreDWG 0.15 gives up at the second group of an
 * ACAD_TABLE (its group 2), so that the DWG file has a table without place,
 * cells and block, and BricsCAD shows nothing at all of a drawing with one in
 * a format before 2010. So the groups are read here, and put in both forms: the
 * cells of the formats up to 2007, and the linked content of those from 2010
 * on, as AutoCAD 2022 writes them (2026-12-27). */

typedef struct
{
  int code;
  char *text;
} Group;

static long
int_of (const Group *g)
{
  return strtol (g->text, NULL, 10);
}

static double
real_of (const Group *g)
{
  return strtod (g->text, NULL);
}

/* The text of a group, in the way the library keeps the texts of a DWG. */
static BITCODE_T
text_of (Dwg_Data *dwg, const char *text)
{
  return dwg->header.version >= R_2007 ? dwg_add_u8_input (dwg, text)
                                       : (BITCODE_T)strdup (text);
}

static BITCODE_H
ref_of (Dwg_Data *dwg, int code, const Group *g)
{
  unsigned long long handle = strtoull (g->text, NULL, 16);
  return handle ? dwg_add_handleref (dwg, code, handle, NULL) : NULL;
}

/* An ACI number: a number of the palette, 0 ByBlock, 256 ByLayer. */
static void
set_color (Dwg_Data *dwg, BITCODE_CMC *color, long aci)
{
  color->index = dwg->header.version < R_2004a || aci == 256 ? aci : 0;
  color->rgb = aci == 0     ? 0xc1000000
               : aci == 256 ? 0xc0000000
                            : 0xc3000000 | (aci & 0xff);
  color->method = color->rgb >> 24;
}

static void
set_true_color (BITCODE_CMC *color, long rgb)
{
  color->rgb = 0xc2000000 | (rgb & 0xffffff);
  color->method = 0xc2;
}

static void
no_color (BITCODE_CMC *color)
{
  color->index = 0;
  color->rgb = 0xc8000000;
  color->method = 0xc8;
}

/* TEXT with the text of G at its end. */
static char *
appended (char *text, const Group *g)
{
  size_t old = text ? strlen (text) : 0;
  char *all = realloc (text, old + strlen (g->text) + 1);
  if (!all)
    return text;
  strcpy (all + old, g->text);
  return all;
}

/* The bytes of TEXT, that is UTF-8, in UTF-16 with a NUL, and their number. */
static BITCODE_TF
utf16_of (const char *text, BITCODE_BL *size)
{
  const unsigned char *in = (const unsigned char *)text;
  unsigned char *all = calloc (strlen (text) + 1, 2), *out = all;

  *size = 0;
  if (!all)
    return NULL;
  while (*in)
    {
      unsigned long c = *in++;
      int more = c >= 0xf0 ? 3 : c >= 0xe0 ? 2 : c >= 0xc0 ? 1 : 0;
      unsigned units[2], i, n = 1;
      if (more)
        c &= 0x3f >> more;
      while (more-- && (*in & 0xc0) == 0x80)
        c = c << 6 | (*in++ & 0x3f);
      units[0] = c;
      if (c > 0xffff)
        {
          units[0] = 0xd800 | ((c - 0x10000) >> 10 & 0x3ff);
          units[1] = 0xdc00 | (c & 0x3ff);
          n = 2;
        }
      for (i = 0; i < n; i++)
        {
          *out++ = units[i] & 0xff;
          *out++ = units[i] >> 8 & 0xff;
        }
    }
  *size = out - all + 2;
  return (BITCODE_TF)all;
}

static void
default_format (Dwg_Data *dwg, Dwg_ContentFormat *format)
{
  format->value_data_type = 0x200;
  format->block_scale = 1.0;
  format->cell_alignment = 1;
  format->text_height = 0.18;
  format->value_format_string = text_of (dwg, "");
  set_color (dwg, &format->content_color, 0);
}

/* The look of a cell, a row or the table that says something of its own. */
static void
own_style (Dwg_Data *dwg, Dwg_CellStyle *style)
{
  style->data_flags = 1;
  style->content_layout = 1;
  no_color (&style->bg_color);
  default_format (dwg, &style->content_format);
}

/* The line EDGE, 1 top, 2 right, 4 bottom, 8 left, of STYLE; it is made when
 * there is none. */
static Dwg_GridFormat *
line_of (Dwg_Data *dwg, Dwg_CellStyle *style, unsigned edge)
{
  BITCODE_BL i;
  Dwg_GridFormat *line;

  for (i = 0; i < style->num_borders; i++)
    if (style->borders[i].index_mask == edge)
      return &style->borders[i];
  if (!style->borders)
    style->borders = calloc (6, sizeof (Dwg_GridFormat));
  if (!style->borders || style->num_borders >= 6)
    return NULL;
  line = &style->borders[style->num_borders++];
  line->parent = style;
  line->index_mask = edge;
  line->border_type = 1;
  line->linewt = -2;
  line->double_line_spacing = 0.045;
  set_color (dwg, &line->color, 0);
  return line;
}

#define LINE_WEIGHT 0x2
#define LINE_COLOR 0x8
#define LINE_VISIBLE 0x10

/* The groups FROM to TO, without the 171, of one cell: C is the cell of the
 * formats up to 2007, T that of the later ones. */
static void
fill_cell (Dwg_Data *dwg, const Group *from, const Group *to,
           Dwg_TABLE_Cell *c, Dwg_TableCell *t)
{
  const Group *g;
  int in_value = 0;
  long flags = 0;
  char *text = NULL, *shown = NULL;
  Dwg_TableCellContent *content = calloc (1, sizeof (Dwg_TableCellContent));
  Dwg_CellStyle *style = &t->cellstyle;
  Dwg_GridFormat *line;
  Dwg_TABLE_value *value;

  if (!content)
    return;
  t->num_cell_contents = 1;
  t->cell_contents = content;
  t->tooltip = text_of (dwg, "");
  style->type = 1;
  own_style (dwg, style);
  content->parent = t;
  content->type = c->type == 2 ? 4 : 1;
  content->has_content_format_overrides = 1;
  default_format (dwg, &content->content_format);
  value = &content->value;
  value->format_flags = 7;
  c->merged_width_flag = c->merged_height_flag = 1;
#define FORMAT content->content_format
#define EDGE(mask, what)                                                      \
  do                                                                          \
    {                                                                         \
      if ((line = line_of (dwg, style, mask)))                                \
        line->border_overrides |= what;                                       \
    }                                                                         \
  while (0)
  for (g = from; g < to; g++)
    if (in_value)
      switch (g->code)
        {
        case 93:
          c->value.format_flags = value->format_flags = int_of (g);
          break;
        case 90:
          c->value.data_type = value->data_type = int_of (g);
          break;
        case 91:
          c->value.data_long = value->data_long = int_of (g);
          break;
        case 140:
          c->value.data_double = value->data_double = real_of (g);
          break;
        case 94:
          c->value.unit_type = value->unit_type = int_of (g);
          break;
        case 1:
        case 2:
        case 3:
          text = appended (text, g);
          break;
        case 300:
          free (c->value.format_string);
          free (value->format_string);
          c->value.format_string = text_of (dwg, g->text);
          value->format_string = text_of (dwg, g->text);
          break;
        case 302:
        case 303:
          shown = appended (shown, g);
          break;
        }
    else
      switch (g->code)
        {
        case 172:
          c->flags = int_of (g);
          break;
        case 173:
          c->is_merged_value = int_of (g);
          break;
        case 174:
          c->is_autofit_flag = int_of (g);
          if (c->is_autofit_flag)
            {
              FORMAT.property_override_flags |= 0x100;
              FORMAT.property_flags |= 0x100;
            }
          break;
        case 175:
          c->merged_width_flag = int_of (g);
          break;
        case 176:
          c->merged_height_flag = int_of (g);
          break;
        case 91:
          flags = int_of (g);
          break;
        case 177:
          /* before 2007 a number of 16 bits */
          flags |= int_of (g) & 0xffff;
          break;
        case 1:
        case 2:
        case 3:
          /* before 2007 the text is not in a value */
          text = appended (text, g);
          break;
        case 178:
          c->virtual_edge_flag = int_of (g);
          break;
        case 145:
          c->rotation = FORMAT.rotation = real_of (g);
          if (c->rotation != 0.0)
            FORMAT.property_override_flags |= 0x4;
          break;
        case 344:
          /* build-libredwg.sh has the library keep it there */
          c->value.data_handle = ref_of (dwg, 5, g);
          content->type = 2;
          content->handle = ref_of (dwg, 5, g);
          break;
        case 340:
          c->block_handle = ref_of (dwg, 5, g);
          content->handle = ref_of (dwg, 5, g);
          break;
        case 144:
          c->block_scale = FORMAT.block_scale = real_of (g);
          FORMAT.property_override_flags |= 0x8;
          break;
        case 179:
          {
            long n = int_of (g);
            if (n <= 0 || n > 5000 || c->attr_defs)
              break;
            c->attr_defs = calloc (n, sizeof (Dwg_TABLE_AttrDef));
            content->attrs = calloc (n, sizeof (Dwg_TableCellContent_Attr));
            if (!c->attr_defs || !content->attrs)
              break;
            /* build-libredwg.sh has the library take it for the first flag */
            c->value.flags = 1;
            for (g++; g < to && g->code == 331; g++)
              {
                BITCODE_BL i = content->num_attrs;
                if (i >= (BITCODE_BL)n)
                  break;
                c->attr_defs[i].parent = c;
                c->attr_defs[i].attdef = ref_of (dwg, 4, g);
                c->attr_defs[i].index = i + 1;
                content->attrs[i].parent = content;
                content->attrs[i].attdef = ref_of (dwg, 4, g);
                content->attrs[i].index = i + 1;
                if (g + 1 < to && g[1].code == 300)
                  g++;
                c->attr_defs[i].text = text_of (dwg, g->code == 300 ? g->text : "");
                content->attrs[i].value
                    = text_of (dwg, g->code == 300 ? g->text : "");
                c->num_attr_defs = content->num_attrs = i + 1;
              }
            g--;
          }
          break;
        case 170:
          c->cell_alignment = style->content_format.cell_alignment = int_of (g);
          style->property_override_flags |= 0x10;
          break;
        case 283:
          c->bg_fill_none = int_of (g);
          style->property_override_flags |= 0x200;
          if (c->bg_fill_none)
            no_color (&style->bg_color);
          break;
        case 63:
          set_color (dwg, &c->bg_color, int_of (g));
          if (!c->bg_fill_none)
            set_color (dwg, &style->bg_color, int_of (g));
          style->property_override_flags |= 0x200;
          break;
        case 421:
          set_true_color (&c->bg_color, int_of (g));
          if (!c->bg_fill_none)
            set_true_color (&style->bg_color, int_of (g));
          break;
        case 64:
          set_color (dwg, &c->content_color, int_of (g));
          set_color (dwg, &FORMAT.content_color, int_of (g));
          FORMAT.property_override_flags |= 0x20;
          break;
        case 422:
          set_true_color (&c->content_color, int_of (g));
          set_true_color (&FORMAT.content_color, int_of (g));
          break;
        case 7:
          {
            Dwg_Object_Ref *ref
                = dwg_find_tablehandle (dwg, g->text, "STYLE");
            if (ref)
              {
                c->text_style
                    = dwg_add_handleref (dwg, 5, ref->absolute_ref, NULL);
                FORMAT.text_style
                    = dwg_add_handleref (dwg, 5, ref->absolute_ref, NULL);
                FORMAT.property_override_flags |= 0x40;
              }
          }
          break;
        case 140:
          c->text_height = FORMAT.text_height = real_of (g);
          FORMAT.property_override_flags |= 0x80;
          break;
#define EDGE_GROUPS(name, mask, color_code, weight_code, hidden_code,         \
                    hidden_flag)                                              \
  case color_code:                                                            \
    set_color (dwg, &c->name##_grid_color, int_of (g));                       \
    EDGE (mask, LINE_COLOR);                                                  \
    if (line)                                                                 \
      set_color (dwg, &line->color, int_of (g));                              \
    break;                                                                    \
  case weight_code:                                                           \
    c->name##_grid_linewt = int_of (g);                                       \
    EDGE (mask, LINE_WEIGHT);                                                 \
    if (line)                                                                 \
      line->linewt = int_of (g);                                              \
    break;                                                                    \
  case hidden_code:                                                           \
    c->name##_visibility = int_of (g);                                        \
    flags |= hidden_flag;                                                     \
    EDGE (mask, LINE_VISIBLE);                                                \
    if (line)                                                                 \
      line->visible = int_of (g);                                             \
    break
          EDGE_GROUPS (top, 1, 69, 279, 289, 0x4000);
          EDGE_GROUPS (right, 2, 65, 275, 285, 0x8000);
          EDGE_GROUPS (bottom, 4, 66, 276, 286, 0x10000);
          EDGE_GROUPS (left, 8, 68, 278, 288, 0x20000);
        case 301:
          in_value = 1;
          break;
        }
  /* a line that is said to be visible has no group for that */
  if (flags & 0x4000)
    EDGE (1, LINE_VISIBLE);
  if (flags & 0x8000)
    EDGE (2, LINE_VISIBLE);
  if (flags & 0x10000)
    EDGE (4, LINE_VISIBLE);
  if (flags & 0x20000)
    EDGE (8, LINE_VISIBLE);
  if (value->data_type || content->type == 4)
    FORMAT.property_override_flags |= 0x3;
  if (value->data_type && content->type != 4)
    FORMAT.value_data_type = value->data_type;
  if (content->type == 4)
    FORMAT.value_data_type = 4;
  if (content->type == 2)
    FORMAT.property_override_flags |= 0x3;
  if (value->data_type == 4)
    {
      if (dwg->header.version >= R_2007)
        {
          c->value.data_date = utf16_of (text ? text : "", &c->value.data_size);
          value->data_date = utf16_of (text ? text : "", &value->data_size);
        }
      else
        value->data_string = text_of (dwg, text ? text : "");
    }
  if (!value->format_string)
    {
      value->format_string = text_of (dwg, "");
      c->value.format_string = text_of (dwg, "");
    }
  value->value_string = text_of (dwg, shown ? shown : "");
  c->value.value_string = text_of (dwg, shown ? shown : "");
  c->text_value = text_of (dwg, dwg->header.version >= R_2007 ? ""
                                : shown                       ? shown
                                : text                        ? text
                                                              : "");
  /* the bit for a content is not in the 16 bits of an older DXF file */
  if ((dwg->header.version < R_2007 && ((text && *text) || content->type == 2))
      || content->num_attrs)
    flags |= 0x40000;
  c->cell_flag_override = flags;
  if (flags)
    c->additional_data_flag = 1;
  free (text);
  free (shown);
}

/* What the table says for all the rows of a type: in the DXF file the types
 * come as data, title and header, in the structure as title, header, data. */
static void
fill_own (Dwg_Data *dwg, const Group *from, const Group *to,
          Dwg_Entity_TABLE *table, Dwg_CellStyle rows[3])
{
  static const int order[3] = { 2, 0, 1 };
  static const unsigned masks[6] = { 1, 0x20, 4, 8, 0x10, 2 };
  const BITCODE_BL flags = table->table_flag_override;
  const Group *g = from;
  int i, edge;
  Dwg_GridFormat *line;

#define NEXT(wanted) (g < to && g->code == (wanted))
  /* AutoCAD has the first two after the others, BricsCAD before them */
  for (; g < to; g++)
    if (g->code == 280)
      table->title_suppressed = int_of (g);
    else if (g->code == 281)
      table->header_suppressed = int_of (g);
    else if (g->code == 70)
      table->flow_direction = int_of (g);
    else if (g->code == 40)
      table->horiz_cell_margin = real_of (g);
    else if (g->code == 41)
      table->vert_cell_margin = real_of (g);
    else
      break;
#define EACH_TYPE(base, code)                                                 \
  for (i = 0; i < 3; i++)                                                     \
    if ((flags & (1UL << ((base) + order[i]))) && NEXT (code))
  EACH_TYPE (17, 7)
  {
    Dwg_Object_Ref *ref = dwg_find_tablehandle (dwg, g->text, "STYLE");
    if (ref)
      ref = dwg_add_handleref (dwg, 5, ref->absolute_ref, NULL);
    if (ref)
      {
        (&table->title_text_style)[order[i]] = ref;
        rows[order[i]].content_format.text_style = ref;
        rows[order[i]].property_override_flags |= 0x40;
      }
    g++;
  }
  EACH_TYPE (20, 140)
  {
    (&table->title_row_height)[order[i]] = real_of (g);
    rows[order[i]].content_format.text_height = real_of (g++);
    rows[order[i]].property_override_flags |= 0x80;
  }
  EACH_TYPE (14, 170)
  {
    (&table->title_row_alignment)[order[i]] = int_of (g);
    rows[order[i]].content_format.cell_alignment = int_of (g++);
    rows[order[i]].property_override_flags |= 0x10;
  }
  EACH_TYPE (11, 63)
  {
    set_color (dwg, &(&table->title_row_fill_color)[order[i]], int_of (g));
    set_color (dwg, &rows[order[i]].bg_color, int_of (g++));
    rows[order[i]].property_override_flags |= 0x200;
  }
  EACH_TYPE (5, 64)
  {
    set_color (dwg, &(&table->title_row_color)[order[i]], int_of (g));
    set_color (dwg, &rows[order[i]].content_format.content_color,
               int_of (g++));
    rows[order[i]].property_override_flags |= 0x20;
  }
  for (i = 0; i < 3; i++)
    for (edge = 0; edge < 6; edge++)
      {
        const int at = 6 * order[i] + edge;
        if ((table->border_color_overrides_flag & (1UL << at))
            && NEXT (64 + edge))
          {
            set_color (dwg, &(&table->title_horiz_top_color)[at], int_of (g));
            if ((line = line_of (dwg, &rows[order[i]], masks[edge])))
              {
                line->border_overrides |= LINE_COLOR;
                set_color (dwg, &line->color, int_of (g));
              }
            g++;
          }
        if ((table->border_lineweight_overrides_flag & (1UL << at))
            && NEXT (274 + edge))
          {
            (&table->title_horiz_top_linewt)[at] = int_of (g);
            if ((line = line_of (dwg, &rows[order[i]], masks[edge])))
              {
                line->border_overrides |= LINE_WEIGHT;
                line->linewt = int_of (g);
              }
            g++;
          }
        if ((table->border_visibility_overrides_flag & (1UL << at))
            && NEXT (284 + edge))
          {
            (&table->title_horiz_top_visibility)[at] = int_of (g);
            if ((line = line_of (dwg, &rows[order[i]], masks[edge])))
              {
                line->border_overrides |= LINE_VISIBLE;
                line->visible = int_of (g);
              }
            g++;
          }
      }
  EACH_TYPE (8, 283)
  {
    (&table->title_row_fill_none)[order[i]] = int_of (g);
    if (int_of (g++))
      no_color (&rows[order[i]].bg_color);
    rows[order[i]].property_override_flags |= 0x200;
  }
}

static void
free_style (Dwg_CellStyle *style)
{
  free (style->content_format.value_format_string);
  free (style->borders);
}

/* The look of the row ROW, a copy of OWN, that of its type. */
static void
copy_style (Dwg_Data *dwg, Dwg_CellStyle *style, const Dwg_CellStyle *own)
{
  if (!own->property_override_flags && !own->num_borders)
    return;
  *style = *own;
  style->type = 2;
  style->content_format.value_format_string = text_of (dwg, "");
  style->borders = NULL;
  if (own->num_borders && (style->borders = calloc (6, sizeof (Dwg_GridFormat))))
    memcpy (style->borders, own->borders, 6 * sizeof (Dwg_GridFormat));
  else
    style->num_borders = 0;
}

/* Give TABLE what the N groups G of its entity say. */
static void
fill_table (Dwg_Data *dwg, Dwg_Object *obj, Dwg_Entity_TABLE *table,
            const Group *g, size_t n)
{
  const Group *end = g + n, *own = NULL, *own_end = NULL;
  Dwg_LinkedTableData *data = &table->tdata;
  Dwg_CellStyle rows[3];
  BITCODE_BL r, c, h = 0, w = 0, cell = 0, merged = 0;
  BITCODE_BL title, header;
  int body = 0, i;

  for (; g < end && g->code != 171; g++)
    {
      if (g->code == 100)
        {
          body = !strcmp (g->text, "AcDbTable");
          continue;
        }
      if (body && own && !own_end)
        {
          if (g->code != 141 && g->code != 142)
            continue;
          own_end = g;
        }
      switch (g->code)
        {
        case 10: table->ins_pt.x = real_of (g); break;
        case 20: table->ins_pt.y = real_of (g); break;
        case 30: table->ins_pt.z = real_of (g); break;
        case 41: if (!body) table->scale.x = real_of (g); break;
        case 42: if (!body) table->scale.y = real_of (g); break;
        case 43: if (!body) table->scale.z = real_of (g); break;
        case 50: table->rotation = real_of (g) * 3.14159265358979323846 / 180.0; break;
        case 210: table->extrusion.x = real_of (g); break;
        case 220: table->extrusion.y = real_of (g); break;
        case 230: table->extrusion.z = real_of (g); break;
        case 342: table->tablestyle = ref_of (dwg, 5, g); break;
        case 343: table->block_header = ref_of (dwg, 5, g); break;
        case 11: table->horiz_direction.x = real_of (g); break;
        case 21: table->horiz_direction.y = real_of (g); break;
        case 31: table->horiz_direction.z = real_of (g); break;
        case 90: if (body) table->flag_for_table_value = int_of (g); break;
        case 91:
          if (body && int_of (g) > 0 && int_of (g) <= 5000)
            table->num_rows = int_of (g);
          break;
        case 92:
          if (body && int_of (g) > 0 && int_of (g) <= 5000)
            table->num_cols = int_of (g);
          break;
        case 93: if (body) table->table_flag_override = int_of (g); break;
        case 94: if (body) table->border_color_overrides_flag = int_of (g); break;
        case 95: if (body) table->border_lineweight_overrides_flag = int_of (g); break;
        case 96:
          if (body)
            {
              table->border_visibility_overrides_flag = int_of (g);
              own = g + 1;
            }
          break;
        case 141:
        case 142:
          if (!body || !table->num_rows || !table->num_cols)
            break;
          if (!table->row_heights)
            {
              table->row_heights = calloc (table->num_rows, sizeof (BITCODE_BD));
              table->col_widths = calloc (table->num_cols, sizeof (BITCODE_BD));
              if (!table->row_heights || !table->col_widths)
                return;
            }
          if (g->code == 141 && h < table->num_rows)
            table->row_heights[h++] = real_of (g);
          if (g->code == 142 && w < table->num_cols)
            table->col_widths[w++] = real_of (g);
          break;
        }
    }
  if (!table->row_heights)
    return;
  table->scale_flag = table->scale.x == 1.0 && table->scale.y == 1.0
                              && table->scale.z == 1.0
                          ? 3
                          : 0;
  table->hor_dir = table->horiz_direction;
  table->unknown_bs = table->flag_for_table_value;
  table->unknown_b = 1;
  table->has_table_overrides = table->table_flag_override != 0;
  table->has_border_color_overrides = table->border_color_overrides_flag != 0;
  table->has_border_lineweight_overrides
      = table->border_lineweight_overrides_flag != 0;
  table->has_border_visibility_overrides
      = table->border_visibility_overrides_flag != 0;
  memset (rows, 0, sizeof (rows));
  for (i = 0; i < 3; i++)
    own_style (dwg, &rows[i]);
  if (own && own_end)
    fill_own (dwg, own, own_end, table, rows);

  /* the content of the formats since 2010 */
  table->ldata.name = text_of (dwg, "");
  table->ldata.description = text_of (dwg, "");
  table->num_cells = (unsigned long)table->num_rows * table->num_cols;
  table->cells = calloc (table->num_cells, sizeof (Dwg_TABLE_Cell));
  data->cols = calloc (table->num_cols, sizeof (Dwg_TableDataColumn));
  data->rows = calloc (table->num_rows, sizeof (Dwg_TableRow));
  if (!table->cells || !data->cols || !data->rows)
    return;
  data->num_cols = table->num_cols;
  data->num_rows = table->num_rows;
  for (c = 0; c < table->num_cols; c++)
    {
      data->cols[c].parent = data;
      data->cols[c].name = text_of (dwg, "");
      data->cols[c].cellstyle.type = 3;
      data->cols[c].width = table->col_widths[c];
    }
  title = table->title_suppressed ? 0 : 1;
  header = table->header_suppressed ? 0 : 1;
  for (r = 0; r < table->num_rows; r++)
    {
      Dwg_TableRow *row = &data->rows[r];
      const int type = r < title ? 0 : r < title + header ? 1 : 2;
      row->parent = data;
      row->height = table->row_heights[r];
      row->style_id = type + 1;
      row->cellstyle.type = 2;
      copy_style (dwg, &row->cellstyle, &rows[type]);
      row->cells = calloc (table->num_cols, sizeof (Dwg_TableCell));
      if (!row->cells)
        return;
      row->num_cells = table->num_cols;
      for (c = 0; c < table->num_cols; c++)
        row->cells[c].row_parent = row;
    }
  for (i = 0; i < 3; i++)
    free_style (&rows[i]);
  for (cell = 0; cell < table->num_cells; cell++)
    {
      const Group *from = g;
      Dwg_TABLE_Cell *old = &table->cells[cell];
      old->parent = table;
      old->type = g < end && g->code == 171 ? int_of (g) : 1;
      if (g < end)
        for (from = ++g; g < end && g->code != 171; g++)
          ;
      r = cell / table->num_cols;
      c = cell % table->num_cols;
      fill_cell (dwg, from, g, old, &data->rows[r].cells[c]);
      if (!old->is_merged_value
          && (old->merged_width_flag > 1 || old->merged_height_flag > 1))
        merged++;
    }
  table->fdata.cellstyle.type = 4;
  if (table->table_flag_override & 0x1c)
    {
      Dwg_CellStyle *style = &table->fdata.cellstyle;
      own_style (dwg, style);
      if (table->table_flag_override & 0x4)
        {
          style->property_override_flags |= 0x10000;
          style->merge_flags = table->flow_direction ? 0x10000 : 0;
        }
      if (table->table_flag_override & 0x18)
        {
          const double across = table->table_flag_override & 0x8
                                    ? table->horiz_cell_margin : 0.06;
          const double down = table->table_flag_override & 0x10
                                  ? table->vert_cell_margin : 0.06;
          style->property_override_flags |= 0x3c00;
          style->margin_override_flags = 1;
          style->vert_margin = style->bottom_margin = down;
          style->horiz_margin = style->right_margin = across;
          style->margin_horiz_spacing = style->margin_vert_spacing = 0.18;
        }
    }
  if (merged
      && (table->fdata.merged_cells
          = calloc (merged, sizeof (Dwg_FormattedTableMerged))))
    for (cell = 0; cell < table->num_cells; cell++)
      {
        const Dwg_TABLE_Cell *old = &table->cells[cell];
        Dwg_FormattedTableMerged *range;
        if (old->is_merged_value
            || (old->merged_width_flag <= 1 && old->merged_height_flag <= 1))
          continue;
        range = &table->fdata.merged_cells[table->fdata.num_merged_cells++];
        range->parent = &table->fdata;
        range->top_row = cell / table->num_cols;
        range->left_col = cell % table->num_cols;
        range->bottom_row = range->top_row + old->merged_height_flag - 1;
        range->right_col = range->left_col + old->merged_width_flag - 1;
      }
  table->break_rows = calloc (1, sizeof (Dwg_TABLE_BreakRow));
  if (table->break_rows)
    {
      table->num_break_rows = 1;
      table->break_rows[0].end = table->num_rows - 1;
    }
  (void)obj;
}

/* ---- Fields ------------------------------------------------------------
 *
 * The DXF reader of LibreDWG 0.15 gives up at the key or the value of a FIELD
 * and leaves the object out, while its owner still names it: AutoCAD refuses
 * the DWG file. So the fields are made here. */

/* The bytes that the hexadecimal digits of TEXT are, at the end of the SIZE
 * bytes of DATA. */
static BITCODE_TF
with_bytes (BITCODE_TF data, size_t *size, const char *text)
{
  const size_t n = strlen (text) / 2;
  unsigned char *all = realloc (data, *size + n + 1);
  size_t i;
  unsigned byte;

  if (!all)
    return data;
  for (i = 0; i < n && sscanf (text + 2 * i, "%2x", &byte) == 1; i++)
    all[(*size)++] = byte;
  return (BITCODE_TF)all;
}

/* Read the value that begins at G into VALUE; the group after it. Since 2007
 * it goes from a group 93 to "ACVALUE_END", before it is the kind, 90, and
 * what follows. */
static const Group *
read_value (Dwg_Data *dwg, const Group *g, const Group *to,
            Dwg_TABLE_value *value)
{
  const int new_form = g < to && g->code == 93;
  char *text = NULL, *shown = NULL, *format = NULL;
  size_t size = 0;
  int kind = 0;

  for (; g < to; g++)
    {
      switch (g->code)
        {
        case 93:
          value->format_flags = int_of (g);
          continue;
        case 90:
          if (kind++)
            break;
          value->data_type = int_of (g);
          continue;
        case 91: value->data_long = int_of (g); continue;
        case 140: value->data_double = real_of (g); continue;
        case 1:
        case 2:
        case 3: text = appended (text, g); continue;
        case 92: continue; /* the size of what follows */
        case 310: value->data_date = with_bytes (value->data_date, &size, g->text); continue;
        case 11: value->data_point.x = value->data_3dpoint.x = real_of (g); continue;
        case 21: value->data_point.y = value->data_3dpoint.y = real_of (g); continue;
        case 31: value->data_3dpoint.z = real_of (g); continue;
        case 330: value->data_handle = ref_of (dwg, 5, g); continue;
        case 94:
          if (!new_form)
            break;
          value->unit_type = int_of (g);
          continue;
        case 300:
          if (!new_form)
            break;
          format = appended (format, g);
          continue;
        case 302:
        case 303: shown = appended (shown, g); continue;
        }
      if (new_form && g->code == 304)
        g++;
      break;
    }
  value->data_size = size;
  value->data_string = text_of (dwg, text ? text : "");
  value->format_string = text_of (dwg, format ? format : "");
  value->value_string = text_of (dwg, shown ? shown : "");
  free (text);
  free (shown);
  free (format);
  return g;
}

/* The number of the class of FIELD in DWG, which is made when there is none;
 * 0 when it cannot be. */
static int
field_class (Dwg_Data *dwg)
{
  int i, pass;

  for (pass = 0; pass < 2; pass++)
    {
      for (i = 0; i < dwg->num_classes; i++)
        if (dwg->dwg_class[i].dxfname
            && !strcmp (dwg->dwg_class[i].dxfname, "FIELD"))
          return dwg->dwg_class[i].number;
      if (dwg_add_class (dwg, "FIELD", "AcDbField", "ObjectDBX Classes", 0)
          < 0)
        break;
    }
  return 0;
}

/* Make the field that the N GROUPS of the DXF file are. */
static void
make_field (Dwg_Data *dwg, const Group *groups, size_t n)
{
  const Group *g, *to = groups + n;
  unsigned long long handle = 0;
  const int number = field_class (dwg);
  Dwg_Object *obj;
  Dwg_Object_FIELD *field;
  BITCODE_BL index = dwg->num_objects, i = 0, childs = 0, objects = 0;
  char *id = NULL, *code = NULL, *format = NULL, *message = NULL,
       *shown = NULL;
  int body = 0, values = 0;

  for (g = groups; g < to && !handle; g++)
    if (g->code == 5)
      handle = strtoull (g->text, NULL, 16);
  if (!handle || !number)
    return;
  obj = dwg_resolve_handle (dwg, handle);
  if (obj && obj->handle.value == handle && obj->fixedtype == DWG_TYPE_FIELD)
    return;
  /* it notes itself that the objects have moved */
  dwg_add_object (dwg);
  if (dwg->num_objects == index)
    return;
  obj = &dwg->object[index];
  obj->parent = dwg;
  if (dwg_setup_FIELD (obj))
    return;
  obj->type = number;
  /* without the object: the library keeps the handle of the object that it
   * has given up, and would call this one a duplicate */
  dwg_add_handle (&obj->handle, 0, handle, NULL);
  obj->tio.object->is_xdic_missing = 1;
  obj->tio.object->xdicobjhandle = dwg_add_handleref (dwg, 3, 0, NULL);
  field = obj->tio.object->tio.FIELD;
  g = groups;
  while (g < to)
    {
      const int c = g->code;
      if (!body)
        {
          if (c == 330)
            obj->tio.object->ownerhandle = ref_of (dwg, 4, g);
          else if (c == 100)
            body = 1;
        }
      else if (values && c == 6 && i < field->num_childval)
        {
          field->childval[i].parent = field;
          field->childval[i].key = text_of (dwg, g->text);
          g = read_value (dwg, g + 1, to, &field->childval[i++].value);
          continue;
        }
      else if (values && c == 7)
        {
          g = read_value (dwg, g + 1, to, &field->value);
          continue;
        }
      else
        switch (c)
          {
          case 1: id = appended (id, g); break;
          case 2:
          case 3: code = appended (code, g); break;
          case 4: format = appended (format, g); break;
          case 90:
            if (!field->childs && int_of (g) > 0 && (size_t)int_of (g) <= n)
              {
                field->num_childs = int_of (g);
                field->childs = calloc (field->num_childs, sizeof (BITCODE_H));
              }
            break;
          case 360:
            if (field->childs && childs < field->num_childs)
              field->childs[childs++] = ref_of (dwg, 3, g);
            break;
          case 97:
            if (!field->objects && int_of (g) > 0 && (size_t)int_of (g) <= n)
              {
                field->num_objects = int_of (g);
                field->objects
                    = calloc (field->num_objects, sizeof (BITCODE_H));
              }
            break;
          case 331:
            if (field->objects && objects < field->num_objects)
              field->objects[objects++] = ref_of (dwg, 5, g);
            break;
          case 91: field->evaluation_option = int_of (g); break;
          case 92: field->filing_option = int_of (g); break;
          case 94: field->field_state = int_of (g); break;
          case 95: field->evaluation_status = int_of (g); break;
          case 96: field->evaluation_error_code = int_of (g); break;
          case 300: message = appended (message, g); break;
          case 93:
            values = 1;
            if (!field->childval && int_of (g) > 0 && (size_t)int_of (g) <= n)
              {
                field->num_childval = int_of (g);
                field->childval = calloc (field->num_childval,
                                          sizeof (Dwg_FIELD_ChildValue));
                if (!field->childval)
                  field->num_childval = 0;
              }
            break;
          case 301:
          case 9: shown = appended (shown, g); break;
          case 98: field->value_string_length = int_of (g); break;
          }
      g++;
    }
  field->num_childs = childs;
  field->num_objects = objects;
  field->num_childval = i;
  field->id = text_of (dwg, id ? id : "");
  field->code = text_of (dwg, code ? code : "");
  field->format = text_of (dwg, format ? format : "");
  field->evaluation_error_msg = text_of (dwg, message ? message : "");
  field->value_string = text_of (dwg, shown ? shown : "");
  free (id);
  free (code);
  free (format);
  free (message);
  free (shown);
}

/* A line of FILE without its end, in a buffer that the caller frees. */
static char *
read_line (FILE *file)
{
  size_t size = 128, n = 0;
  char *line = malloc (size);
  int c;

  while (line && (c = getc (file)) != EOF && c != '\n')
    {
      if (n + 1 >= size)
        {
          char *more = realloc (line, size *= 2);
          if (!more)
            break;
          line = more;
        }
      line[n++] = c;
    }
  if (!line || (!n && feof (file)))
    {
      free (line);
      return NULL;
    }
  if (n && line[n - 1] == '\r')
    n--;
  line[n] = 0;
  return line;
}

/* Fill the table that the N GROUPS of the DXF file are. */
static void
complete_table (Dwg_Data *dwg, const Group *groups, size_t n)
{
  size_t i;
  Dwg_Object *obj = NULL;

  for (i = 0; i < n && !obj; i++)
    if (groups[i].code == 5)
      obj = dwg_resolve_handle (dwg, strtoull (groups[i].text, NULL, 16));
  if (obj && obj->fixedtype == DWG_TYPE_TABLE && obj->tio.entity
      && obj->tio.entity->tio.TABLE && !obj->tio.entity->tio.TABLE->cells)
    fill_table (dwg, obj, obj->tio.entity->tio.TABLE, groups, n);
}

/* Fill the tables of DWG, and make its fields, from the text DXF file it was
 * read from. */
static void
complete_from_dxf (Dwg_Data *dwg, const char *dxf_path)
{
  FILE *file = fopen (dxf_path, "rb");
  Group *groups = NULL;
  size_t n = 0, size = 0;
  void (*completer) (Dwg_Data *, const Group *, size_t) = NULL;
  char *code, *text;

  if (!file)
    return;
  while ((code = read_line (file)) && (text = read_line (file)))
    {
      const int number = atoi (code);
      free (code);
      if (number == 0)
        {
          if (completer)
            completer (dwg, groups, n);
          while (n)
            free (groups[--n].text);
          completer = !strcmp (text, "ACAD_TABLE") ? complete_table
                      : !strcmp (text, "FIELD")    ? make_field
                                                   : NULL;
          free (text);
        }
      else if (completer)
        {
          if (n == size)
            {
              Group *more
                  = realloc (groups, (size = size ? 2 * size : 256) * sizeof *more);
              if (!more)
                {
                  free (text);
                  break;
                }
              groups = more;
            }
          groups[n].code = number;
          groups[n++].text = text;
        }
      else
        free (text);
    }
  while (n)
    free (groups[--n].text);
  free (groups);
  fclose (file);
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
  complete_from_dxf (&dwg, dxf_path);
  error = dwg_write_file (dwg_path, &dwg);

  dwg_free (&dwg);
  return error;
}
