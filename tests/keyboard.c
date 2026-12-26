// A keyboard for the tests: keyboard LAYOUTS GROUP, such as "us,ru" 1. Reads
// lines like "18" or "ctrl 46" and presses that key, numbered as in
// linux/input-event-codes.h. Unlike made-up key events, these go through the
// real layout, so the panel sees what it would from a keyboard.
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "virtual-keyboard.h"

static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *manager;

static void found(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
  if (!strcmp(interface, wl_seat_interface.name))
    seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
  else if (!strcmp(interface, zwp_virtual_keyboard_manager_v1_interface.name))
    manager = wl_registry_bind(registry, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void lost(void *data, struct wl_registry *registry, uint32_t name) {}
static const struct wl_registry_listener listener = { found, lost };

int main(int argc, char **argv) {
  if (argc != 3) return 2;
  struct wl_display *display = wl_display_connect(NULL);
  if (!display) return 1;
  wl_registry_add_listener(wl_display_get_registry(display), &listener, NULL);
  wl_display_roundtrip(display);
  if (!seat || !manager) return 1;

  struct xkb_rule_names names = { .layout = argv[1] };
  struct xkb_keymap *keymap = xkb_keymap_new_from_names(xkb_context_new(0), &names, 0);
  if (!keymap) return 1;
  char *text = xkb_keymap_get_as_string(keymap, XKB_KEYMAP_FORMAT_TEXT_V1);
  size_t size = strlen(text) + 1;
  int fd = memfd_create("keymap", 0);
  if (fd < 0 || write(fd, text, size) != (ssize_t)size) return 1;

  uint32_t group = atoi(argv[2]), ctrl = 1u << xkb_keymap_mod_get_index(keymap, XKB_MOD_NAME_CTRL), time = 0;
  struct zwp_virtual_keyboard_v1 *keyboard = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(manager, seat);
  zwp_virtual_keyboard_v1_keymap(keyboard, 1, fd, size);
  zwp_virtual_keyboard_v1_modifiers(keyboard, 0, 0, 0, group);
  wl_display_roundtrip(display);

  char line[64];
  while (fgets(line, sizeof line, stdin)) {
    int held = !strncmp(line, "ctrl ", 5), key = atoi(line + (held ? 5 : 0));
    if (held) zwp_virtual_keyboard_v1_modifiers(keyboard, ctrl, 0, 0, group);
    zwp_virtual_keyboard_v1_key(keyboard, time++, key, WL_KEYBOARD_KEY_STATE_PRESSED);
    zwp_virtual_keyboard_v1_key(keyboard, time++, key, WL_KEYBOARD_KEY_STATE_RELEASED);
    if (held) zwp_virtual_keyboard_v1_modifiers(keyboard, 0, 0, 0, group);
    if (wl_display_roundtrip(display) < 0) return 1;
  }
  return 0;
}
