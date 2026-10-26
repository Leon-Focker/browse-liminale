#include <stddef.h>
#include <emscripten.h>
#include <ecl/ecl.h>

extern void init_browse_liminale(cl_object);

static int ecl_ready = 0;

/* Embed the JS function playNote to be callabe from C */
EM_JS(void, js_play_note, (double start, double dur, double pitch, double vel), {
  playNote(start, dur, pitch, vel);
});

/* playNote Interface for Lisp */
static cl_object wecl_play_note(cl_object start, cl_object dur,
                                cl_object pitch, cl_object vel) {
  js_play_note(ecl_to_double(start), ecl_to_double(dur),
               ecl_to_double(pitch), ecl_to_double(vel));
  return ECL_NIL;
}

/* init ECL */
static void init_lisp(void) {
  char *argv[] = {"app", NULL};
  cl_boot(1, argv);
  /* Define C functions for Lisp */
  ecl_def_c_function(c_string_to_object("CL-USER::%PLAY-NOTE"),
                     (cl_objectfn_fixed)wecl_play_note, 4);
  /* Load Lisp Program */
  ecl_init_module(NULL, init_browse_liminale);
  ecl_ready = 1;
}

/* Called from JS, start ECL and eval a Lisp form */
EMSCRIPTEN_KEEPALIVE
void eval_lisp(const char *form) {
  if (!ecl_ready) {
    init_lisp();
  }
  cl_eval(c_string_to_object(form));
}

int main(void) {
  return 0;
}
