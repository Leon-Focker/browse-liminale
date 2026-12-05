#include <stddef.h>
#include <stdlib.h>
#include <emscripten.h>
#include <ecl/ecl.h>

extern void init_browse_liminale(cl_object);

static int ecl_ready = 0;

#define FIELDS 6                      /* instr_nr, start-ms, dur-ms, freq, vel, delay_ms */

static double *notes_buf = NULL;
static int notes_cap = 0;             /* capacity in notes */

static void ensure_cap(int n) {
  if (n <= notes_cap) return;
  notes_cap = n * 2;
  notes_buf = realloc(notes_buf, notes_cap * FIELDS * sizeof(double));
}

/* Flatten a Lisp list of (start dur freq vel) into notes_buf. Returns count. */
static int flatten_notes(cl_object notes) {
  int len = (int)ecl_length(notes);
  ensure_cap(len);
  int i = 0;
  for (cl_object l = notes; !Null(l); l = ecl_cdr(l), i++) {
    cl_object note = ecl_car(l);
    for (int j = 0; j < FIELDS; j++) {
      notes_buf[i * FIELDS + j] = ecl_to_double(ecl_car(note));
      note = ecl_cdr(note);
    }
  }
  return len;
}

static void init_lisp(void) {
  char *argv[] = {"app", NULL};
  cl_boot(1, argv);
  /* Functions to be called from Lisp would be defined here like this: */
  /* ecl_def_c_function(c_string_to_object("CL-USER::%PLAY-NOTE"), */
  /*                    (cl_objectfn_fixed)wecl_play_note, 4); */
  ecl_init_module(NULL, init_browse_liminale);
  ecl_ready = 1;
}

/* Called from JS: start ECL if needed and eval a Lisp form */
EMSCRIPTEN_KEEPALIVE
void eval_lisp(const char *form) {
  if (!ecl_ready) init_lisp();
  cl_eval(c_string_to_object(form));
}

/* (liminale::js-generate-notes-until horizon-ms) -> note count */
EMSCRIPTEN_KEEPALIVE
int generate_notes(double horizon_ms) {
  static cl_object fn = NULL;
  int n = 0;
  if (!ecl_ready) init_lisp();
  if (!fn) fn = c_string_to_object("LIMINALE::JS-GENERATE-NOTES-UNTIL");

  CL_CATCH_ALL_BEGIN(ecl_process_env()) {
    n = flatten_notes(cl_funcall(2, fn, ecl_make_fixnum(horizon_ms)));
  } CL_CATCH_ALL_END;
  return n;
}

EMSCRIPTEN_KEEPALIVE
int set_cursor(double time_ms) {
  static cl_object fn = NULL;
  int ok = 0;
  if (!ecl_ready) init_lisp();
  if (!fn) fn = c_string_to_object("LIMINALE::JS-SET-CURSOR");

  CL_CATCH_ALL_BEGIN(ecl_process_env()) {
    cl_funcall(2, fn, ecl_make_fixnum(time_ms));
    ok = 1;
  } CL_CATCH_ALL_END;
  return ok;
}

EMSCRIPTEN_KEEPALIVE
int start_loop(void) {
  static cl_object fn = NULL;
  int ok = 0;
  if (!ecl_ready) init_lisp();
  if (!fn) fn = c_string_to_object("LIMINALE::JS-START-LOOP");

  CL_CATCH_ALL_BEGIN(ecl_process_env()) {
    cl_funcall(1, fn);
    ok = 1;
  } CL_CATCH_ALL_END;
  return ok;
}

EMSCRIPTEN_KEEPALIVE
int set_seed(double value) {
  static cl_object fn = NULL;
  int ok = 0;
  if (!ecl_ready) init_lisp();
  if (!fn) fn = c_string_to_object("LIMINALE::JS-SET-SEED");

  CL_CATCH_ALL_BEGIN(ecl_process_env()) {
    cl_funcall(2, fn, ecl_make_double_float(value));
    ok = 1;
  } CL_CATCH_ALL_END;
  return ok;
}

EMSCRIPTEN_KEEPALIVE
int set_rest_parameter(double value) {
  static cl_object fn = NULL;
  int ok = 0;
  if (!ecl_ready) init_lisp();
  if (!fn) fn = c_string_to_object("LIMINALE::JS-SET-REST-PARAMETER");

  CL_CATCH_ALL_BEGIN(ecl_process_env()) {
    cl_funcall(2, fn, ecl_make_double_float(value));
    ok = 1;
  } CL_CATCH_ALL_END;
  return ok;
}

/* Call after generate_notes/demo_notes (realloc may move the buffer) */
EMSCRIPTEN_KEEPALIVE
double *notes_buffer(void) { return notes_buf; }

int main(void) {
  return 0;
}


/* This would define the function wecl_play_note which could then be called from Lisp */
/* EM_JS(void, js_play_note, (double start, double dur, double pitch, double vel), { */
/*   playNote(start, dur, pitch, vel); */
/* }); */

/* static cl_object wecl_play_note(cl_object start, cl_object dur, */
/*                                 cl_object pitch, cl_object vel) { */
/*   js_play_note(ecl_to_double(start), ecl_to_double(dur), */
/*                ecl_to_double(pitch), ecl_to_double(vel)); */
/*   return ECL_NIL; */
/* } */

/* EOF wrapper.c */
