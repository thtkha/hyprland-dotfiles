#define _GNU_SOURCE
#include <errno.h>
#include <inttypes.h>
#include <linux/input-event-codes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

#include "virtual-keyboard-unstable-v1.h"
#include "wlr-virtual-pointer-unstable-v1.h"

struct seat_protocols {
    struct wl_seat *seat;
    struct zwp_virtual_keyboard_manager_v1 *keyboard;
    struct zwlr_virtual_pointer_manager_v1 *pointer;
};

static void fail(const char *message) {
    fprintf(stderr, "%s\n", message);
    exit(1);
}

static void bind_protocol(void *data, struct wl_registry *registry, uint32_t name,
                          const char *interface, uint32_t version) {
    struct seat_protocols *protocols = data;
    if (version < 1)
        return;

    if (!protocols->seat && !strcmp(interface, wl_seat_interface.name))
        protocols->seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
    else if (!strcmp(interface, zwp_virtual_keyboard_manager_v1_interface.name))
        protocols->keyboard = wl_registry_bind(registry, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
    else if (!strcmp(interface, zwlr_virtual_pointer_manager_v1_interface.name))
        protocols->pointer = wl_registry_bind(registry, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
}

static void remove_protocol(void *data, struct wl_registry *registry, uint32_t name) {
    (void)data;
    (void)registry;
    (void)name;
}

static uint32_t milliseconds(void) {
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC, &now) < 0)
        fail("Could not read the monotonic clock");
    return (uint32_t)(1000 * now.tv_sec + now.tv_nsec / 1000000);
}

static const char *modifier_keysym(const char *text) {
    if (!strcasecmp(text, "super") || !strcasecmp(text, "logo"))
        return "Super_L";
    if (!strcasecmp(text, "ctrl"))
        return "Control_L";
    if (!strcasecmp(text, "alt"))
        return "Alt_L";
    if (!strcasecmp(text, "shift"))
        return "Shift_L";
    return text;
}

static xkb_keycode_t keycode_for(struct xkb_keymap *keymap, const char *name) {
    xkb_keysym_t target = xkb_keysym_from_name(modifier_keysym(name), XKB_KEYSYM_CASE_INSENSITIVE);
    if (target == XKB_KEY_NoSymbol)
        return XKB_KEYCODE_INVALID;

    for (xkb_keycode_t code = xkb_keymap_min_keycode(keymap); code <= xkb_keymap_max_keycode(keymap); ++code) {
        const xkb_keysym_t *symbols;
        int count = xkb_keymap_key_get_syms_by_level(keymap, code, 0, 0, &symbols);
        if (count == 1 && xkb_keysym_to_lower(symbols[0]) == xkb_keysym_to_lower(target))
            return code;
    }
    return XKB_KEYCODE_INVALID;
}

static void change_key(struct zwp_virtual_keyboard_v1 *keyboard, struct xkb_state *state,
                       xkb_keycode_t code, int pressed) {
    // Wayland uses evdev codes. The XKB map numbers each key eight higher.
    zwp_virtual_keyboard_v1_key(keyboard, milliseconds(), code - 8,
        pressed ? WL_KEYBOARD_KEY_STATE_PRESSED : WL_KEYBOARD_KEY_STATE_RELEASED);
    xkb_state_update_key(state, code, pressed ? XKB_KEY_DOWN : XKB_KEY_UP);
    zwp_virtual_keyboard_v1_modifiers(keyboard,
        xkb_state_serialize_mods(state, XKB_STATE_MODS_DEPRESSED),
        xkb_state_serialize_mods(state, XKB_STATE_MODS_LATCHED),
        xkb_state_serialize_mods(state, XKB_STATE_MODS_LOCKED),
        xkb_state_serialize_layout(state, XKB_STATE_LAYOUT_EFFECTIVE));
}

static int keymap_fd(const char *map, size_t size) {
    int fd = memfd_create("trial-keymap", MFD_CLOEXEC);
    if (fd < 0)
        fail("Could not create the virtual keyboard keymap file");
    for (size_t written = 0; written < size;) {
        ssize_t result = write(fd, map + written, size - written);
        if (result < 0 && errno == EINTR)
            continue;
        if (result <= 0)
            fail("Could not write the virtual keyboard keymap");
        written += (size_t)result;
    }
    return fd;
}

static void send_keys(struct seat_protocols *protocols, char *combo) {
    if (!protocols->keyboard)
        fail("The private compositor does not advertise virtual keyboard support");

    struct xkb_rule_names rules = {.rules = "evdev", .model = "pc105", .layout = "us"};
    struct xkb_context *context = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    struct xkb_keymap *keymap = context ? xkb_keymap_new_from_names(context, &rules, XKB_KEYMAP_COMPILE_NO_FLAGS) : NULL;
    struct xkb_state *state = keymap ? xkb_state_new(keymap) : NULL;
    if (!state)
        fail("Could not initialize the US evdev XKB keymap");

    xkb_keycode_t keys[8];
    size_t count = 0;
    for (const char *name; (name = strsep(&combo, "+"));) {
        if (count == sizeof(keys) / sizeof(*keys))
            fail("Too many keys in one chord");
        xkb_keycode_t code = keycode_for(keymap, name);
        if (code == XKB_KEYCODE_INVALID || code < 8) {
            fprintf(stderr, "Unknown key %s\n", name);
            exit(2);
        }
        keys[count++] = code;
    }
    char *map = xkb_keymap_get_as_string(keymap, XKB_KEYMAP_FORMAT_TEXT_V1);
    if (!map)
        fail("Could not serialize the US evdev XKB keymap");
    size_t size = strlen(map) + 1;
    int fd = keymap_fd(map, size);
    struct zwp_virtual_keyboard_v1 *keyboard = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(protocols->keyboard, protocols->seat);
    zwp_virtual_keyboard_v1_keymap(keyboard, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, (uint32_t)size);
    close(fd);
    free(map);
    for (size_t i = 0; i < count; ++i)
        change_key(keyboard, state, keys[i], 1);
    while (count > 0)
        change_key(keyboard, state, keys[--count], 0);
    zwp_virtual_keyboard_v1_destroy(keyboard);
    xkb_state_unref(state);
    xkb_keymap_unref(keymap);
    xkb_context_unref(context);
}

static uint32_t dimension(const char *text) {
    char *end;
    errno = 0;
    uintmax_t value = strtoumax(text, &end, 10);
    if (text == end || *end || errno || value > UINT32_MAX)
        fail("Pointer coordinates and extents must be unsigned integers");
    return (uint32_t)value;
}

static void sync_pointer(struct wl_display *display) {
    if (wl_display_roundtrip(display) < 0)
        fail("Could not synchronize the virtual pointer");
    // Let the destination acknowledge pointer focus or button state before
    // issuing another action. This also separates press and release for slurp.
    struct timespec delay = {.tv_nsec = 50000000};
    nanosleep(&delay, NULL);
}

static void send_pointer(struct wl_display *display, struct seat_protocols *protocols,
                         char **args, int drag, uint32_t button) {
    if (!protocols->pointer)
        fail("The private compositor does not advertise virtual pointer support");
    uint32_t x = dimension(args[0]);
    uint32_t y = dimension(args[1]);
    uint32_t to_x = drag ? dimension(args[2]) : x;
    uint32_t to_y = drag ? dimension(args[3]) : y;
    uint32_t width = dimension(args[drag ? 4 : 2]);
    uint32_t height = dimension(args[drag ? 5 : 3]);
    if (x >= width || y >= height || to_x >= width || to_y >= height)
        fail("Pointer coordinates must be inside the given extent");

    struct zwlr_virtual_pointer_v1 *pointer =
        zwlr_virtual_pointer_manager_v1_create_virtual_pointer(protocols->pointer, protocols->seat);
    // A second motion after entering the surface delivers local coordinates
    // even when a client appeared with no pointer focus yet.
    zwlr_virtual_pointer_v1_motion_absolute(pointer, milliseconds(),
        x + (x + 1 < width), y, width, height);
    zwlr_virtual_pointer_v1_frame(pointer);
    sync_pointer(display);
    zwlr_virtual_pointer_v1_motion_absolute(pointer, milliseconds(), x, y, width, height);
    zwlr_virtual_pointer_v1_frame(pointer);
    sync_pointer(display);
    zwlr_virtual_pointer_v1_button(pointer, milliseconds(), button, WL_POINTER_BUTTON_STATE_PRESSED);
    zwlr_virtual_pointer_v1_frame(pointer);
    sync_pointer(display);
    if (drag) {
        zwlr_virtual_pointer_v1_motion_absolute(pointer, milliseconds(), to_x, to_y, width, height);
        zwlr_virtual_pointer_v1_frame(pointer);
        sync_pointer(display);
    }
    zwlr_virtual_pointer_v1_button(pointer, milliseconds(), button, WL_POINTER_BUTTON_STATE_RELEASED);
    zwlr_virtual_pointer_v1_frame(pointer);
    zwlr_virtual_pointer_v1_destroy(pointer);
}

int main(int argc, char **argv) {
    int click = argc == 7 && !strcmp(argv[2], "click");
    int right_click = argc == 7 && !strcmp(argv[2], "right-click");
    int drag = argc == 9 && !strcmp(argv[2], "drag");
    if ((argc != 3 && !click && !right_click && !drag) || argv[1][0] != '/')
        fail("Usage: tests/input KEY[+KEY…] | click|right-click X Y WIDTH HEIGHT | drag X1 Y1 X2 Y2 WIDTH HEIGHT");

    struct wl_display *display = wl_display_connect(argv[1]);
    if (!display)
        fail("Could not connect to the private compositor");
    struct seat_protocols protocols = {0};
    struct wl_registry *registry = wl_display_get_registry(display);
    const struct wl_registry_listener listener = {.global = bind_protocol, .global_remove = remove_protocol};
    wl_registry_add_listener(registry, &listener, &protocols);
    if (wl_display_roundtrip(display) < 0 || !protocols.seat)
        fail("Could not discover the private Wayland seat");

    if (click || right_click || drag)
        send_pointer(display, &protocols, argv + 3, drag, right_click ? BTN_RIGHT : BTN_LEFT);
    else
        send_keys(&protocols, argv[2]);
    int result = wl_display_roundtrip(display);
    int display_error = wl_display_get_error(display);
    wl_display_disconnect(display);
    // Exit shortcuts can close the socket before the compositor replies.
    if (result < 0 && display_error != EPIPE && display_error != ECONNRESET)
        fail("The private compositor rejected the input");
}
