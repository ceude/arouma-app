/* The art engine as the app sees it. Plain C: usable from Swift without a bridge. All strings are UTF-8. */
#ifndef AROUMA_H
#define AROUMA_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct ar_sheet ar_sheet;
/* 0…1. Return false to stop. May be called from any thread. */
typedef bool (*ar_progress)(void *user, double fraction);

/* Folder that holds the font files. Call once at start. */
void ar_set_fonts(const char *folder);
/* request: {"family":{person tree},"wishes":{…}} (see person.h). layout: result of an earlier ar_layout_json, or NULL to place the family now.
   Returns NULL on failure or stop; *error then holds a text to be freed with ar_free (may be NULL when stopped). */
ar_sheet *ar_open(const char *request, const char *layout, ar_progress cb, void *user, char **error);
void ar_close(ar_sheet *s);
/* The placement, to be kept with the family so that the same sheet comes back at once. Free with ar_free. */
char *ar_layout_json(const ar_sheet *s);
/* {"misread":0,"overlap":0,…}: all zero means every name stands at its own father and nothing touches. Free with ar_free. */
char *ar_faults_json(const ar_sheet *s);
/* [{"id":12,"x":…,"y":…,"w":…,"h":…,"ang":…}] in millimetres. Free with ar_free. */
char *ar_names_json(const ar_sheet *s);
void ar_size(const ar_sheet *s, double *width_mm, double *height_mm);
/* Paints any rectangle of the finished sheet (pixels at px_per_mm, origin top left) as RGBA, opaque. Any split into rectangles gives the same picture. */
bool ar_render(ar_sheet *s, double px_per_mm, int x, int y, int w, int h, uint8_t *rgba, size_t stride, ar_progress cb, void *user);
/* Lays a watermark over a rectangle painted by ar_render with the same numbers. size: of the letters in pixels; strength 0…1.
   Pieces marked one by one fit together like the painting itself. */
bool ar_mark(const ar_sheet *s, double px_per_mm, int x, int y, int w, int h, uint8_t *rgba, size_t stride, const char *text, double size, double strength);
/* Print file: one page at true size plus bleed. Writes strip by strip, so memory stays small. */
bool ar_write_pdf(ar_sheet *s, double px_per_mm, double bleed_mm, const char *path, const char *title, ar_progress cb, void *user);
/* JPEG picture, longest side in pixels; text (may be NULL) is laid across it as a watermark, strength 0…1. */
bool ar_write_jpeg(ar_sheet *s, int longest_px, int quality, const char *watermark, double strength, const char *path, ar_progress cb, void *user);
void ar_free(char *text);
const char *ar_version(void);
#ifdef __cplusplus
}
#endif
#endif
