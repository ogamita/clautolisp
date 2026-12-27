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
/* so are these, in src/encode.h */
extern void downconvert_TABLESTYLE (Dwg_Object *obj);
extern void upconvert_TABLESTYLE (Dwg_Object *obj);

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

/* The lines of a style since 2010, in the order of the groups 274 to 279:
 * top, inside horizontal, bottom, left, inside vertical, right. */
static const unsigned line_masks[6] = { 1, 2, 4, 8, 0x10, 0x20 };
#define RIGHT_LINE 0x20

/* The line EDGE, one of line_masks, of STYLE; it is made when there is
 * none. */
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
          EDGE_GROUPS (right, RIGHT_LINE, 65, 275, 285, 0x8000);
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
    EDGE (RIGHT_LINE, LINE_VISIBLE);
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

/* The rows of kind K of TABLE have no fill when NONE. */
static void
fill_none (Dwg_Entity_TABLE *table, Dwg_CellStyle rows[3], int k, long none)
{
  (&table->title_row_fill_none)[k] = none;
  if (none)
    no_color (&rows[k].bg_color);
  rows[k].property_override_flags |= 0x200;
}

/* What the table says for all the rows of a type: in the DXF file the types
 * come as data, title and header, in the structure as title, header, data. */
static void
fill_own (Dwg_Data *dwg, const Group *from, const Group *to,
          Dwg_Entity_TABLE *table, Dwg_CellStyle rows[3])
{
  static const int order[3] = { 2, 0, 1 };
  const BITCODE_BL flags = table->table_flag_override;
  const Group *g = from;
  int i, edge, filled = 0;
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
  /* AutoCAD has the fill before the lines, that of every kind of rows with
   * its lines, and 63 for the colour of the left ones */
  for (i = 0; i < 3; i++)
    {
      if ((flags & (1UL << (8 + order[i]))) && NEXT (283))
        {
          fill_none (table, rows, order[i], int_of (g++));
          filled |= 1 << i;
        }
      for (edge = 0; edge < 6; edge++)
        {
          const int at = 6 * order[i] + edge;
          const unsigned long bit = 1UL << at;
          unsigned seen = 0;
          for (; g < to; g++)
            {
              unsigned what = 0;
              if (g->code == 274 + edge)
                what = table->border_lineweight_overrides_flag & bit
                       ? LINE_WEIGHT : 0;
              else if (g->code == 284 + edge)
                what = table->border_visibility_overrides_flag & bit
                       ? LINE_VISIBLE : 0;
              else if (g->code == 64 + edge || (edge == 3 && g->code == 63))
                what = table->border_color_overrides_flag & bit
                       ? LINE_COLOR : 0;
              if (!what || (seen & what))
                break;
              seen |= what;
              line = line_of (dwg, &rows[order[i]], line_masks[edge]);
              if (line)
                line->border_overrides |= what;
              if (what == LINE_WEIGHT)
                {
                  (&table->title_horiz_top_linewt)[at] = int_of (g);
                  if (line)
                    line->linewt = int_of (g);
                }
              else if (what == LINE_VISIBLE)
                {
                  (&table->title_horiz_top_visibility)[at] = int_of (g);
                  if (line)
                    line->visible = int_of (g);
                }
              else
                {
                  set_color (dwg, &(&table->title_horiz_top_color)[at],
                             int_of (g));
                  if (line)
                    set_color (dwg, &line->color, int_of (g));
                }
            }
        }
    }
  EACH_TYPE (8, 283)
  if (!(filled & 1 << i))
    fill_none (table, rows, order[i], int_of (g++));
}

static void
free_style (Dwg_CellStyle *style)
{
  free (style->content_format.value_format_string);
  free (style->borders);
}

/* The look STYLE of a row, a copy of OWN, that of its type; with the lines,
 * as AutoCAD has them, when it is the FIRST one of the type. */
static void
copy_style (Dwg_Data *dwg, Dwg_CellStyle *style, const Dwg_CellStyle *own,
            int first)
{
  if (!own->property_override_flags && !(first && own->num_borders))
    return;
  *style = *own;
  style->type = 2;
  style->content_format.value_format_string = text_of (dwg, "");
  style->borders = NULL;
  if (first && own->num_borders
      && (style->borders = calloc (6, sizeof (Dwg_GridFormat))))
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
  int body = 0, i, last = 0;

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
      copy_style (dwg, &row->cellstyle, &rows[type], !r || last != type);
      last = type;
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

/* Put CODE and TEXT, which belongs to it from now on, at the end of the N
 * GROUPS, that have place for SIZE; 0 when there is no more memory. */
static int
add_group (Group **groups, size_t *n, size_t *size, int code, char *text)
{
  if (*n == *size)
    {
      Group *more
          = realloc (*groups, (*size = *size ? 2 * *size : 256) * sizeof *more);
      if (!more)
        return 0;
      *groups = more;
    }
  (*groups)[*n].code = code;
  (*groups)[(*n)++].text = text;
  return 1;
}

/* ---- Tables of a DWG file ----------------------------------------------
 *
 * The DXF writer of LibreDWG 0.15 puts the columns of an ACAD_TABLE before
 * its rows, what the table says for all its cells at the end, and of the
 * tables of the formats since 2010 it leaves out the looks, the fields, the
 * kinds and the blocks of the cells. So the groups of a table are written
 * here, in the order in which AutoCAD 2022 has them (2026-12-27). */

static void
put_int (FILE *out, int code, long value)
{
  fprintf (out, "%3d\r\n%6ld\r\n", code, value);
}

static void
put_real (FILE *out, int code, double value)
{
  fprintf (out, "%3d\r\n%.16g\r\n", code, value);
}

static void
put_handle (FILE *out, int code, BITCODE_H ref)
{
  fprintf (out, "%3d\r\n%llX\r\n", code,
           ref ? (unsigned long long)ref->absolute_ref : 0ULL);
}

/* A text of the DWG file in the encoding of the DXF file; to be freed. */
static char *
text_from (const Dwg_Data *dwg, BITCODE_T text)
{
  if (!text)
    return strdup ("");
  return dwg->header.from_version >= R_2007 ? bit_convert_TU ((BITCODE_TU)text)
                                            : strdup ((char *)text);
}

/* TEXT in pieces of 250 characters, the last one with CODE, those before it
 * with MORE. */
static void
put_text (FILE *out, int code, int more, const char *text, int utf8)
{
  while (text)
    {
      const char *end = text;
      int n = 0;
      for (; *end && n < 250; n++)
        for (end++; utf8 && (*end & 0xc0) == 0x80; end++)
          ;
      fprintf (out, "%3d\r\n", *end ? more : code);
      for (; text < end; text++)
        if (*text == '\n')
          fputs ("^J", out);
        else if (*text == '\r')
          fputs ("^M", out);
        else
          putc (*text, out);
      fputs ("\r\n", out);
      if (!*end)
        return;
    }
}

static long
aci_of (const Dwg_Data *dwg, const BITCODE_CMC *color)
{
  switch (color->rgb >> 24 & 0xff)
    {
    case 0xc0: return 256;
    case 0xc1: return 0;
    case 0xc2: return dwg_find_color_index (color->rgb & 0xffffff);
    case 0xc3: return color->rgb & 0xff;
    }
  return color->index;
}

/* The name of the text style REF; to be freed. */
static char *
style_name (Dwg_Data *dwg, BITCODE_H ref)
{
  Dwg_Object *obj = ref ? dwg_ref_object (dwg, ref) : NULL;
  if (!obj || obj->fixedtype != DWG_TYPE_STYLE)
    return strdup ("Standard");
  return text_from (dwg, obj->tio.object->tio.STYLE->name);
}

static void
put_style (FILE *out, Dwg_Data *dwg, BITCODE_H ref)
{
  char *name = style_name (dwg, ref);
  put_text (out, 7, 7, name, 1);
  free (name);
}

/* The value of a cell since 2007; ELSEWHERE when it is that of a field or a
 * block. */
static void
put_value (FILE *out, Dwg_Data *dwg, const Dwg_TABLE_value *value,
           int elsewhere)
{
  char *text;
  BITCODE_BL i;

  put_int (out, 93, elsewhere ? 1 : value->format_flags);
  put_int (out, 90, elsewhere ? 4 : value->data_type);
  if (!elsewhere && !(value->format_flags & 1))
    switch (value->data_type)
      {
      case 0:
      case 1:
        put_int (out, 91, (int32_t)value->data_long);
        break;
      case 2:
        put_real (out, 140, value->data_double);
        break;
      case 4:
        /* LibreDWG keeps the bytes, in UTF-16 with a NUL */
        if (value->data_date && value->data_size > 1)
          {
            BITCODE_TU wide = calloc (value->data_size / 2 + 1, 2);
            if (!wide)
              break;
            for (i = 0; i < value->data_size / 2; i++)
              wide[i] = (unsigned char)value->data_date[2 * i]
                        | (unsigned char)value->data_date[2 * i + 1] << 8;
            text = bit_convert_TU (wide);
            free (wide);
          }
        else
          text = text_from (dwg, value->data_string);
        put_text (out, 1, 2, text ? text : "", 1);
        free (text);
        break;
      case 8:
        put_int (out, 92, value->data_size);
        for (i = 0; value->data_date && i < value->data_size; i++)
          {
            if (i % 127 == 0)
              fprintf (out, "%s310\r\n", i ? "\r\n" : "");
            fprintf (out, "%02X", (unsigned char)value->data_date[i]);
          }
        if (i)
          fputs ("\r\n", out);
        break;
      case 16:
        put_real (out, 11, value->data_point.x);
        put_real (out, 21, value->data_point.y);
        break;
      case 32:
        put_real (out, 11, value->data_3dpoint.x);
        put_real (out, 21, value->data_3dpoint.y);
        put_real (out, 31, value->data_3dpoint.z);
        break;
      case 64:
        put_handle (out, 330, value->data_handle);
        break;
      }
  put_int (out, 94, value->unit_type);
  text = text_from (dwg, value->format_string);
  put_text (out, 300, 300, text, 1);
  free (text);
  text = text_from (dwg, value->value_string);
  put_text (out, 302, 303, text, 1);
  free (text);
  fputs ("304\r\nACVALUE_END\r\n", out);
}

/* The cell C, that says of its own what FLAGS say. */
static void
put_cell (FILE *out, Dwg_Data *dwg, const Dwg_TABLE_Cell *c,
          unsigned long flags, const Dwg_TABLE_value *value)
{
  const int old = dwg->header.from_version < R_2007;
  const int recent = dwg->header.from_version >= R_2010b;
  const int field = c->value.data_handle && c->value.data_handle->absolute_ref;
  BITCODE_BL i;
  char *text;

  put_int (out, 171, c->type);
  put_int (out, 172, c->flags);
  put_int (out, 173, c->is_merged_value);
  put_int (out, 174, c->is_autofit_flag);
  put_int (out, 175, c->merged_width_flag);
  put_int (out, 176, c->merged_height_flag);
  if (old)
    put_int (out, 177, (int16_t)(flags & 0xffff));
  else
    put_int (out, 91, flags);
  put_int (out, 178, c->virtual_edge_flag);
  put_real (out, 145, c->rotation);
  if (c->type == 2)
    {
      put_handle (out, 340, c->block_handle);
      put_real (out, 144, c->block_scale);
      if (c->num_attr_defs && c->attr_defs)
        {
          put_int (out, 179, c->num_attr_defs);
          for (i = 0; i < c->num_attr_defs; i++)
            {
              put_handle (out, 331, c->attr_defs[i].attdef);
              text = text_from (dwg, c->attr_defs[i].text);
              put_text (out, 300, 300, text, !old);
              free (text);
            }
        }
    }
  else if (field)
    put_handle (out, 344, c->value.data_handle);
  else if (old)
    {
      text = text_from (dwg, c->text_value);
      put_text (out, 1, 3, text, 0);
      free (text);
    }
  if (flags & 0x1)
    put_int (out, 170, c->cell_alignment);
  if (flags & 0x4)
    put_int (out, 63, aci_of (dwg, &c->bg_color));
  if (flags & 0x8)
    put_int (out, 64, aci_of (dwg, &c->content_color));
  if (flags & 0x2)
    put_int (out, 283, c->bg_fill_none);
  if (flags & 0x10)
    put_style (out, dwg, c->text_style);
  if (flags & 0x20)
    put_real (out, 140, c->text_height);
#define PUT_EDGE(name, at, color, weight, hidden)                             \
  if (flags & 0x400 << at)                                                    \
    put_int (out, weight, (int16_t)c->name##_grid_linewt);                    \
  if (flags & 0x4000 << at && c->name##_visibility)                           \
    put_int (out, hidden, c->name##_visibility);                              \
  if (flags & 0x40 << at)                                                     \
  put_int (out, color, aci_of (dwg, &c->name##_grid_color))
  PUT_EDGE (right, 1, 65, 275, 285);
  PUT_EDGE (bottom, 2, 66, 276, 286);
  PUT_EDGE (left, 3, 68, 278, 288);
  PUT_EDGE (top, 0, 69, 279, 289);
  if (!old)
    {
      put_int (out, 92, 0);
      fputs ("301\r\nCELL_VALUE\r\n", out);
      put_value (out, dwg, value, recent && (field || c->type == 2));
    }
}

/* What the line LINE of a cell or a row says: whether it has a weight, a
 * color and whether it is seen. */
#define SAYS(line, what) ((line)->border_overrides & (what))

/* Give C the cell T of the formats since 2010; the flags that say what it has
 * of its own. The text, the kind and the marks of T are in its first content. */
static unsigned long
older_cell (const Dwg_TableCell *t, Dwg_TABLE_Cell *c)
{
  static const struct
  {
    unsigned mask;
    int at;
  } edges[4] = { { 1, 0 }, { RIGHT_LINE, 1 }, { 4, 2 }, { 8, 3 } };
  const Dwg_TableCellContent *content
      = t->num_cell_contents && t->cell_contents ? t->cell_contents : NULL;
  const Dwg_CellStyle *style = &t->cellstyle;
  const unsigned long own = style->property_override_flags;
  const unsigned long said
      = content ? content->content_format.property_override_flags : 0;
  unsigned long flags = 0;
  BITCODE_BL i, k;

  c->type = content && content->type == 4 ? 2 : 1;
  c->merged_width_flag = c->merged_height_flag = 1;
  if (content)
    {
      const Dwg_ContentFormat *f = &content->content_format;
      c->rotation = f->rotation;
      c->is_autofit_flag = (said & f->property_flags & 0x100) != 0;
      c->block_scale = f->block_scale;
      if (content->type == 4)
        c->block_handle = content->handle;
      else if (content->type == 2)
        c->value.data_handle = content->handle;
      if (content->value.data_type || content->type != 1)
        flags |= 0x40000;
    }
#define OWN(bit) ((own | said) & (bit))
  if (own & 0x10)
    {
      flags |= 0x1;
      c->cell_alignment = style->content_format.cell_alignment;
    }
  if (own & 0x200)
    {
      c->bg_color = style->bg_color;
      c->bg_fill_none = (style->bg_color.rgb >> 24 & 0xff) == 0xc8;
      flags |= c->bg_fill_none ? 0x2 : 0x6;
    }
#define EITHER(bit) (said & (bit) ? &content->content_format : &style->content_format)
  if (OWN (0x20))
    {
      flags |= 0x8;
      c->content_color = EITHER (0x20)->content_color;
    }
  if (OWN (0x40))
    {
      flags |= 0x10;
      c->text_style = EITHER (0x40)->text_style;
    }
  if (OWN (0x80))
    {
      flags |= 0x20;
      c->text_height = EITHER (0x80)->text_height;
    }
  for (i = 0; style->borders && i < style->num_borders; i++)
    for (k = 0; k < 4; k++)
      {
        const Dwg_GridFormat *line = &style->borders[i];
        if (line->index_mask != edges[k].mask || !line->border_overrides)
          continue;
        c->flags |= 1 << k;
        flags |= (SAYS (line, LINE_COLOR) ? 0x40UL : 0) << k
                 | (SAYS (line, LINE_WEIGHT) ? 0x400UL : 0) << k
                 | (SAYS (line, LINE_VISIBLE) ? 0x4000UL : 0) << k;
        switch (k)
          {
#define GIVE_EDGE(name)                                                       \
  c->name##_grid_color = line->color;                                         \
  c->name##_grid_linewt = line->linewt;                                       \
  c->name##_visibility = line->visible;                                       \
  break
          case 0: GIVE_EDGE (top);
          case 1: GIVE_EDGE (right);
          case 2: GIVE_EDGE (bottom);
          case 3: GIVE_EDGE (left);
          }
      }
  return flags;
}

/* Give TABLE, of a format since 2010, what the older formats say for all the
 * cells: each kind of row has it in its rows, the first of which counts. */
static void
older_own (Dwg_Data *dwg, Dwg_Entity_TABLE *table)
{
  const Dwg_LinkedTableData *data = &table->tdata;
  const Dwg_CellStyle *all = &table->fdata.cellstyle;
  Dwg_Object *style
      = table->tablestyle ? dwg_ref_object (dwg, table->tablestyle) : NULL;
  int no_title = 0, no_header = 0, first;
  unsigned long flags = 0;
  int seen[3] = { 0, 0, 0 };
  BITCODE_BL r, i, edge;

  if (style && style->fixedtype == DWG_TYPE_TABLESTYLE)
    {
      no_title = style->tio.object->tio.TABLESTYLE->is_title_suppressed;
      no_header = style->tio.object->tio.TABLESTYLE->is_header_suppressed;
    }
  first = data->num_rows ? data->rows[0].style_id : 1;
  table->title_suppressed = first != 1;
  r = first == 1;
  table->header_suppressed
      = data->num_rows > r && data->rows[r].style_id != 2;
  if (table->title_suppressed != no_title)
    flags |= 0x1;
  if (table->header_suppressed != no_header)
    flags |= 0x2;
  if (all->property_override_flags & 0x10000)
    {
      flags |= 0x4;
      table->flow_direction = (all->merge_flags & 0x10000) != 0;
    }
  if (all->property_override_flags & 0x3c00)
    {
      flags |= 0x18;
      table->horiz_cell_margin = all->horiz_margin;
      table->vert_cell_margin = all->vert_margin;
    }
  for (r = 0; r < data->num_rows; r++)
    {
      const Dwg_TableRow *row = &data->rows[r];
      const Dwg_CellStyle *own = &row->cellstyle;
      const Dwg_ContentFormat *format = &own->content_format;
      const int k = row->style_id - 1;
      const unsigned long says = own->property_override_flags;
      if (k < 0 || k > 2 || seen[k]++)
        continue;
      if (says & 0x10)
        {
          flags |= 0x4000UL << k;
          (&table->title_row_alignment)[k] = format->cell_alignment;
        }
      if (says & 0x20)
        {
          flags |= 0x20UL << k;
          (&table->title_row_color)[k] = format->content_color;
        }
      if (says & 0x40)
        {
          flags |= 0x20000UL << k;
          (&table->title_text_style)[k] = format->text_style;
        }
      if (says & 0x80)
        {
          flags |= 0x100000UL << k;
          (&table->title_row_height)[k] = format->text_height;
        }
      if (says & 0x200)
        {
          flags |= 0x900UL << k;
          (&table->title_row_fill_color)[k] = own->bg_color;
          (&table->title_row_fill_none)[k]
              = (own->bg_color.rgb >> 24 & 0xff) == 0xc8;
        }
      for (i = 0; own->borders && i < own->num_borders; i++)
        for (edge = 0; edge < 6; edge++)
          {
            const Dwg_GridFormat *line = &own->borders[i];
            const int at = 6 * k + edge;
            if (line->index_mask != line_masks[edge])
              continue;
            if (SAYS (line, LINE_COLOR))
              {
                table->border_color_overrides_flag |= 1UL << at;
                (&table->title_horiz_top_color)[at] = line->color;
              }
            if (SAYS (line, LINE_WEIGHT))
              {
                table->border_lineweight_overrides_flag |= 1UL << at;
                (&table->title_horiz_top_linewt)[at] = line->linewt;
              }
            if (SAYS (line, LINE_VISIBLE))
              {
                table->border_visibility_overrides_flag |= 1UL << at;
                (&table->title_horiz_top_visibility)[at] = line->visible;
              }
          }
    }
  table->table_flag_override = flags;
  table->flag_for_table_value = table->flow_direction ? 6 : 0x16;
}

/* What TABLE says for all its cells. */
static void
put_own (FILE *out, Dwg_Data *dwg, Dwg_Entity_TABLE *table)
{
  static const int order[3] = { 2, 0, 1 };
  static const int colors[6] = { 64, 65, 66, 63, 68, 69 };
  const unsigned long flags = table->table_flag_override;
  int i, edge;

  put_int (out, 93, flags);
  put_int (out, 94, table->border_color_overrides_flag);
  put_int (out, 95, table->border_lineweight_overrides_flag);
  put_int (out, 96, table->border_visibility_overrides_flag);
  if (flags & 0x4)
    put_int (out, 70, table->flow_direction);
  if (flags & 0x8)
    put_real (out, 40, table->horiz_cell_margin);
  if (flags & 0x10)
    put_real (out, 41, table->vert_cell_margin);
  if (flags & 0x1)
    put_int (out, 280, table->title_suppressed);
  if (flags & 0x2)
    put_int (out, 281, table->header_suppressed);
#define EACH_OWN(base)                                                        \
  for (i = 0; i < 3; i++)                                                     \
    if (flags & 1UL << ((base) + order[i]))
  EACH_OWN (17)
    put_style (out, dwg, (&table->title_text_style)[order[i]]);
  EACH_OWN (20)
    put_real (out, 140, (&table->title_row_height)[order[i]]);
  EACH_OWN (14)
    put_int (out, 170, (&table->title_row_alignment)[order[i]]);
  EACH_OWN (11)
    put_int (out, 63, aci_of (dwg, &(&table->title_row_fill_color)[order[i]]));
  EACH_OWN (5)
    put_int (out, 64, aci_of (dwg, &(&table->title_row_color)[order[i]]));
  for (i = 0; i < 3; i++)
    {
      if (flags & 1UL << (8 + order[i]))
        put_int (out, 283, (&table->title_row_fill_none)[order[i]]);
      for (edge = 0; edge < 6; edge++)
        {
          const int at = 6 * order[i] + edge;
          if (table->border_lineweight_overrides_flag & 1UL << at)
            put_int (out, 274 + edge,
                     (int16_t)(&table->title_horiz_top_linewt)[at]);
          if (table->border_visibility_overrides_flag & 1UL << at)
            put_int (out, 284 + edge,
                     (&table->title_horiz_top_visibility)[at]);
          if (table->border_color_overrides_flag & 1UL << at)
            put_int (out, colors[edge],
                     aci_of (dwg, &(&table->title_horiz_top_color)[at]));
        }
    }
}

static void
put_group (FILE *out, const Group *g)
{
  fprintf (out, "%3d\r\n%s\r\n", g->code, g->text);
}

/* Write what TABLE says of itself, after the groups of its place, as AutoCAD
 * does. */
static void
put_table (FILE *out, Dwg_Data *dwg, Dwg_Entity_TABLE *table)
{
  const int recent = dwg->header.from_version >= R_2010b;
  const Dwg_LinkedTableData *data = &table->tdata;
  BITCODE_BL rows = recent ? data->num_rows : table->num_rows;
  BITCODE_BL cols = recent ? data->num_cols : table->num_cols;
  BITCODE_BL r, c, k;

  if (table->extrusion.x != 0.0 || table->extrusion.y != 0.0
      || table->extrusion.z != 1.0)
    {
      put_real (out, 210, table->extrusion.x);
      put_real (out, 220, table->extrusion.y);
      put_real (out, 230, table->extrusion.z);
    }
  fputs ("100\r\nAcDbTable\r\n", out);
  if (recent)
    {
      older_own (dwg, table);
      table->horiz_direction = table->hor_dir;
      put_int (out, 280, 0);
    }
  put_handle (out, 342, table->tablestyle);
  put_handle (out, 343, table->block_header);
  put_real (out, 11, table->horiz_direction.x);
  put_real (out, 21, table->horiz_direction.y);
  put_real (out, 31, table->horiz_direction.z);
  put_int (out, 90, table->flag_for_table_value);
  put_int (out, 91, rows);
  put_int (out, 92, cols);
  put_own (out, dwg, table);
  for (r = 0; r < rows; r++)
    put_real (out, 141, recent ? data->rows[r].height : table->row_heights[r]);
  for (c = 0; c < cols; c++)
    put_real (out, 142, recent ? data->cols[c].width : table->col_widths[c]);
  for (r = 0; r < rows; r++)
    for (c = 0; c < cols; c++)
      if (recent)
        {
          static const Dwg_TABLE_value nothing = { 0, 7 };
          const Dwg_TableRow *row = &data->rows[r];
          const Dwg_TableCell *cell
              = row->cells && c < row->num_cells ? &row->cells[c] : NULL;
          const Dwg_TABLE_value *value = &nothing;
          Dwg_TABLE_Cell older;
          Dwg_TABLE_AttrDef attributes[16];
          unsigned long flags = 0;
          memset (&older, 0, sizeof (older));
          older.type = older.merged_width_flag = older.merged_height_flag = 1;
          if (cell)
            {
              flags = older_cell (cell, &older);
              if (cell->num_cell_contents && cell->cell_contents)
                {
                  const Dwg_TableCellContent *content = cell->cell_contents;
                  value = &content->value;
                  for (k = 0; content->attrs && k < content->num_attrs && k < 16; k++)
                    {
                      attributes[k].attdef = content->attrs[k].attdef;
                      attributes[k].text = content->attrs[k].value;
                    }
                  older.num_attr_defs = k;
                  older.attr_defs = attributes;
                }
            }
          for (k = 0; k < table->fdata.num_merged_cells; k++)
            {
              const Dwg_FormattedTableMerged *m = &table->fdata.merged_cells[k];
              if (r < m->top_row || r > m->bottom_row || c < m->left_col
                  || c > m->right_col)
                continue;
              if (r == m->top_row && c == m->left_col)
                {
                  older.merged_width_flag = m->right_col - m->left_col + 1;
                  older.merged_height_flag = m->bottom_row - m->top_row + 1;
                }
              else
                older.is_merged_value = 1;
            }
          put_cell (out, dwg, &older, flags, value);
        }
      else
        {
          const Dwg_TABLE_Cell *cell = &table->cells[r * cols + c];
          put_cell (out, dwg, cell,
                    cell->additional_data_flag || dwg->header.from_version >= R_2007
                        ? cell->cell_flag_override : 0,
                    &cell->value);
        }
}

/* Write the rows of one kind, ROWS, of the table style STYLE; since 2010 they
 * are its cell style ID. */
static void
put_row_style (FILE *out, Dwg_Data *dwg, const Dwg_Object_TABLESTYLE *style,
               const Dwg_TABLESTYLE_rowstyle *rows, BITCODE_BL id)
{
  const Dwg_TABLESTYLE_border *line = &rows->top_border;
  char *name = style_name (dwg, rows->text_style);
  const int utf8 = dwg->header.from_version >= R_2007;
  BITCODE_BL i;

  put_text (out, 7, 7, name ? name : "Standard", utf8);
  free (name);
  put_real (out, 140, rows->text_height);
  put_int (out, 170, rows->text_alignment);
  put_int (out, 62, aci_of (dwg, &rows->text_color));
  put_int (out, 63, rows->has_bgcolor ? aci_of (dwg, &rows->fill_color) : 7);
  put_int (out, 283, rows->has_bgcolor);
  if (dwg->header.from_version >= R_2007)
    {
      /* downconvert_TABLESTYLE leaves the format out */
      BITCODE_T own = (BITCODE_T)rows->format_string;
      char *format;
      for (i = 0; style->cellstyles && i < style->num_cellstyles; i++)
        if (style->cellstyles[i].id == id)
          own = style->cellstyles[i]
                    .cellstyle.content_format.value_format_string;
      format = text_from (dwg, own);
      put_int (out, 90, rows->data_type);
      put_int (out, 91, rows->unit_type);
      put_text (out, 1, 1, format ? format : "", utf8);
      free (format);
    }
  for (i = 0; i < 6; i++)
    {
      put_int (out, 274 + i, (int16_t)line[i].linewt);
      put_int (out, 284 + i, line[i].visible);
      put_int (out, 64 + i, aci_of (dwg, &line[i].color));
    }
}

/* LibreDWG 0.15 takes the inside horizontal and the right lines of a cell
 * style for one another: change them in the N STYLES, before it makes the rows
 * of the older formats of them or after it has made them of those. */
static void
exchange_lines (Dwg_TABLESTYLE_cellstyle *styles, BITCODE_BL n)
{
  BITCODE_BL i;

  for (i = 0; styles && i < n; i++)
    {
      Dwg_GridFormat *lines = styles[i].cellstyle.borders, line;
      if (!lines || styles[i].cellstyle.num_borders != 6
          || lines[1].index_mask != line_masks[1]
          || lines[5].index_mask != line_masks[5])
        continue;
      line = lines[1];
      lines[1] = lines[5];
      lines[5] = line;
      lines[1].index_mask = line_masks[1];
      lines[5].index_mask = line_masks[5];
    }
}

/* Write what the table style STYLE of OBJ says of itself, as AutoCAD does. */
static void
put_table_style (FILE *out, Dwg_Data *dwg, Dwg_Object *obj,
                 Dwg_Object_TABLESTYLE *style)
{
  const int recent = dwg->header.from_version >= R_2010b;
  char *name = text_from (dwg, style->name);

  if (recent)
    {
      exchange_lines (style->cellstyles, style->num_cellstyles);
      downconvert_TABLESTYLE (obj);
      exchange_lines (style->cellstyles, style->num_cellstyles);
      style->flow_direction
          = (style->sty.cellstyle.merge_flags & 0x10000) != 0;
      put_int (out, 280, 0);
    }
  put_text (out, 3, 3, name ? name : "", dwg->header.from_version >= R_2007);
  free (name);
  put_int (out, 70, style->flow_direction);
  put_int (out, 71, style->flags);
  put_real (out, 40, style->horiz_cell_margin);
  put_real (out, 41, style->vert_cell_margin);
  put_int (out, 280, style->is_title_suppressed);
  put_int (out, 281, style->is_header_suppressed);
  put_row_style (out, dwg, style, &style->data_rowstyle, 3);
  put_row_style (out, dwg, style, &style->title_rowstyle, 1);
  put_row_style (out, dwg, style, &style->header_rowstyle, 2);
}

/* Write to TEXTS what the tables and table styles of DWG say of themselves:
 * LibreDWG's DXF writer, that puts it otherwise, also changes colours of
 * tables. The places where the text of every object begins and, after the
 * last, ends; NULL when there is no such object or no memory. */
static long *
put_texts (FILE *texts, Dwg_Data *dwg)
{
  long *places = calloc (dwg->num_objects + 1, sizeof *places);
  int any = 0;
  BITCODE_BL i;

  for (i = 0; places && i < dwg->num_objects; i++)
    {
      Dwg_Object *obj = &dwg->object[i];
      places[i] = ftell (texts);
      if (obj->fixedtype == DWG_TYPE_TABLE && obj->tio.entity
          && obj->tio.entity->tio.TABLE)
        put_table (texts, dwg, obj->tio.entity->tio.TABLE);
      else if (obj->fixedtype == DWG_TYPE_TABLESTYLE && obj->tio.object
               && obj->tio.object->tio.TABLESTYLE)
        put_table_style (texts, dwg, obj, obj->tio.object->tio.TABLESTYLE);
      else
        continue;
      any = 1;
    }
  if (places)
    places[i] = ftell (texts);
  if (!any)
    {
      free (places);
      return NULL;
    }
  return places;
}

/* Copy the bytes of TEXTS from FROM to TO to OUT. */
static void
copy_text (FILE *texts, long from, long to, FILE *out)
{
  int c;

  fseek (texts, from, SEEK_SET);
  for (; from < to && (c = getc (texts)) != EOF; from++)
    putc (c, out);
}

/* Write the object whose N GROUPS LibreDWG has written, with its own text,
 * that TEXTS has from FROM to TO. */
static void
put_object (FILE *out, const Group *groups, size_t n, int table, FILE *texts,
            long from, long to)
{
  const char *class = table ? "AcDbBlockReference" : "AcDbTableStyle";
  const Group *g = groups, *end = groups + n, *own;
  int body;

  for (; g < end && !(g->code == 100 && !strcmp (g->text, class)); g++)
    put_group (out, g);
  fprintf (out, "100\r\n%s\r\n", class);
  if (table)
    {
      for (own = g; own < end && own->code != 2; own++)
        ;
      if (own < end)
        put_group (out, own);
      for (body = 0, own = g + 1; own < end && !body; own++)
        if (own->code == 100)
          body = 1;
        else if (own->code == 10 || own->code == 20 || own->code == 30
                 || (own->code >= 41 && own->code <= 43)
                 || (own->code == 50 && real_of (own) != 0.0))
          put_group (out, own);
    }
  copy_text (texts, from, to, out);
  for (own = g; own < end && own->code != 1001; own++)
    ;
  for (; own < end; own++)
    put_group (out, own);
}

/* Copy the DXF file FROM, that LibreDWG has written, to OUT, with the tables
 * and table styles as TEXTS has them, whose PLACES put_texts has given. */
static void
copy_with_tables (FILE *from, FILE *out, Dwg_Data *dwg, FILE *texts,
                  const long *places)
{
  Group *groups = NULL;
  size_t n = 0, size = 0, i;
  int kind = 0;
  char *code, *text;

  while ((code = read_line (from)) && (text = read_line (from)))
    {
      const int number = atoi (code);
      if (number == 0 && kind)
        {
          Dwg_Object *obj = NULL;
          for (i = 0; i < n && !obj; i++)
            if (groups[i].code == 5)
              obj = dwg_resolve_handle (dwg,
                                        strtoull (groups[i].text, NULL, 16));
          if (obj && places[obj->index] < places[obj->index + 1])
            put_object (out, groups, n, kind == 1, texts, places[obj->index],
                        places[obj->index + 1]);
          else
            for (i = 0; i < n; i++)
              put_group (out, &groups[i]);
          while (n)
            free (groups[--n].text);
        }
      if (number == 0)
        kind = !strcmp (text, "ACAD_TABLE")   ? 1
               : !strcmp (text, "TABLESTYLE") ? 2
                                              : 0;
      else if (kind && add_group (&groups, &n, &size, number, text))
        {
          free (code);
          continue;
        }
      fprintf (out, "%s\r\n%s\r\n", code, text);
      free (code);
      free (text);
    }
  while (n)
    free (groups[--n].text);
  free (groups);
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

/* LibreDWG's DXF reader makes a black of BYLAYER. */
static void
mend_color (Dwg_Data *dwg, BITCODE_CMC *color)
{
  if (color->index == 256 && color->rgb == 0xc2000000)
    set_color (dwg, color, 256);
}

static void
mend_row_style (Dwg_Data *dwg, Dwg_TABLESTYLE_rowstyle *rows)
{
  Dwg_TABLESTYLE_border *line = &rows->top_border;
  int i;

  mend_color (dwg, &rows->text_color);
  mend_color (dwg, &rows->fill_color);
  for (i = 0; i < 6; i++)
    mend_color (dwg, &line[i].color);
}

/* Give the table styles of DWG, that LibreDWG's DXF reader has filled as the
 * DWG formats before 2010 want them, what the later formats want. */
static void
complete_table_styles (Dwg_Data *dwg)
{
  static const char *const names[3] = { "_TITLE", "_HEADER", "_DATA" };
  BITCODE_BL i, k, j;

  for (i = 0; i < dwg->num_objects; i++)
    {
      Dwg_Object *obj = &dwg->object[i];
      Dwg_Object_TABLESTYLE *style;
      if (obj->fixedtype != DWG_TYPE_TABLESTYLE || !obj->tio.object
          || !(style = obj->tio.object->tio.TABLESTYLE))
        continue;
      mend_row_style (dwg, &style->data_rowstyle);
      mend_row_style (dwg, &style->title_rowstyle);
      mend_row_style (dwg, &style->header_rowstyle);
      if (dwg->header.version <= R_2007 || style->cellstyles)
        continue;
      upconvert_TABLESTYLE (obj);
      exchange_lines (style->cellstyles, style->num_cellstyles);
      /* the rest as AutoCAD writes it */
      style->unknown_bl2 = 101;
      if (style->flow_direction)
        style->sty.cellstyle.merge_flags |= 0x10000;
      set_color (dwg, &style->sty.cellstyle.content_format.content_color, 0);
      /* LibreDWG's names are constants, that are not to be freed */
      style->sty.name = text_of (dwg, "Table");
      for (k = 0; style->cellstyles && k < style->num_cellstyles; k++)
        {
          Dwg_CellStyle *look = &style->cellstyles[k].cellstyle;
          const Dwg_TABLESTYLE_rowstyle *rows
              = k == 0   ? &style->title_rowstyle
                : k == 1 ? &style->header_rowstyle
                         : &style->data_rowstyle;
          char *format = rows->format_string
                             ? bit_convert_TU ((BITCODE_TU)rows->format_string)
                             : NULL;
          look->content_format.value_format_string
              = text_of (dwg, format ? format : "");
          free (format);
          style->cellstyles[k].name = text_of (dwg, names[k % 3]);
          look->margin_horiz_spacing = look->margin_vert_spacing = 0.18;
          for (j = 0; look->borders && j < look->num_borders; j++)
            look->borders[j].double_line_spacing = 0.045;
        }
    }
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
          if (!add_group (&groups, &n, &size, number, text))
            {
              free (text);
              break;
            }
        }
      else
        free (text);
    }
  while (n)
    free (groups[--n].text);
  free (groups);
  fclose (file);
}

/* PATH and END, to be freed. */
static char *
path_with (const char *path, const char *end)
{
  char *all = malloc (strlen (path) + strlen (end) + 1);
  return all ? strcat (strcpy (all, path), end) : NULL;
}

int
clal_dwg_to_dxf (const char *dwg_path, const char *dxf_path)
{
  Dwg_Data dwg;
  Bit_Chain dat;
  /* the files beside the wanted one are passing ones */
  char *first = path_with (dxf_path, ".lib");
  char *second = path_with (dxf_path, ".tab");
  FILE *texts = NULL;
  long *places = NULL;
  int error;

  memset (&dwg, 0, sizeof (dwg));
  memset (&dat, 0, sizeof (dat));

  error = dwg_read_file (dwg_path, &dwg);
  if (error >= DWG_ERR_CRITICAL)
    goto done;

  if (first && second && (texts = fopen (second, "w+b")))
    places = put_texts (texts, &dwg);

  dat.version = dwg.header.version;
  dat.from_version = dwg.header.from_version;
  dat.opts = dwg.opts;
  dat.fh = fopen (places ? first : dxf_path, "wb");
  if (!dat.fh)
    {
      error = -1;
      goto done;
    }

  error = dwg_write_dxf (&dat, &dwg);

  fclose (dat.fh);
  if (places)
    {
      FILE *from = fopen (first, "rb"), *out = fopen (dxf_path, "wb");
      if (from && out)
        copy_with_tables (from, out, &dwg, texts, places);
      else
        error = -1;
      if (from)
        fclose (from);
      if (out && fclose (out))
        error = -1;
      remove (first);
    }

done:
  if (texts)
    {
      fclose (texts);
      remove (second);
    }
  free (places);
  free (first);
  free (second);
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
  complete_table_styles (&dwg);
  complete_from_dxf (&dwg, dxf_path);
  error = dwg_write_file (dwg_path, &dwg);

  dwg_free (&dwg);
  return error;
}
