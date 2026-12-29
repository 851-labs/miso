// Menus, alerts and the chords of the menu bar, for menu_host.blood. Linux has no menus that every desktop shares, so
// the host draws them over the app's frame, inside the window. Included at the end of shell_linux.c.

enum { UI_ANSWER_POPUP = 1u, UI_ANSWER_BAR = 2u, UI_ANSWER_DIALOG = 3u, UI_ANSWER_LATER = 4u };
enum { UI_ASK_BAR = 1u, UI_ASK_ALERT = 2u, UI_ASK_FILES = 3u, UI_ASK_SHEET = 4u, UI_ASK_PHOTOS = 5u, UI_ASK_FILL = 6u };
enum { TAG_ITEM = 1, TAG_LINE = 2, TAG_SUBMENU = 3, TAG_END = 4, TAG_HEADER = 5, TAG_STANDARD = 6, TAG_ROW = 7, TAG_LATER = 8 };
enum { ITEM_ENABLED = 1, ITEM_CHECKED = 2, ITEM_KEY = 4, ITEM_SYMBOL = 8, ITEM_DESTRUCTIVE = 16, ITEM_TINTED = 64, ITEM_UNDER = 128 };
enum { MENUS_DEEP = 40, LEVELS = 8, ALERT_BUTTONS = 8 };

#define MENU_ROW 25.0f
#define MENU_LINE 11.0f
#define MENU_PAD 5.0f
#define MENU_TEXT 13.0f
#define MENU_LEAD 24.0f
#define MENU_CELL 30.0f

// ---- The bytes of menu.blood

typedef struct { const uint8_t *at, *end; bool bad; } OwnWire;
typedef struct { const uint8_t *at; uint32_t len; } OwnWords;

static uint32_t wire_number(OwnWire *w, uint32_t bytes) {
    if (w->bad || (size_t)(w->end - w->at) < bytes) { w->bad = true; return 0u; }
    uint32_t n = 0u;
    for (uint32_t i = 0u; i < bytes; i++) n |= (uint32_t)w->at[i] << (8u * i);
    w->at += bytes;
    return n;
}
static OwnWords wire_words(OwnWire *w, uint32_t bytes) {
    uint32_t len = wire_number(w, bytes);
    if (w->bad || (size_t)(w->end - w->at) < len) { w->bad = true; return (OwnWords){ 0 }; }
    OwnWords words = { w->at, len };
    w->at += len;
    return words;
}
static uint32_t wire_ink(OwnWire *w) {
    uint32_t r = wire_number(w, 1u), g = wire_number(w, 1u), b = wire_number(w, 1u);
    return r << 24 | g << 16 | b << 8 | 0xFFu;
}

typedef struct {
    uint8_t tag, flags, command;
    uint32_t id, key, mods, tint, under;
    OwnWords label, symbol;
    uint32_t inside; // the list of a submenu, or 0
    bool asked;      // the app knows that it opened
} OwnItem;
typedef struct { OwnItem *items; uint32_t count, cap; } OwnList;
typedef struct { uint32_t list; Box box; int32_t lit; float scroll, tall; } OwnLevel;

typedef struct OwnMenu {
    uint32_t token, kind;
    OwnList *lists;
    uint32_t list_count, list_cap;
    uint8_t **wires; // what the words point into
    uint32_t wire_count;
    uint64_t first_len; // of wires[0], which F10 reads again
    OwnLevel levels[LEVELS];
    uint32_t depth;
    float from_x, from_y;
    bool moved; // so that the release of the press that opened it chooses nothing
} OwnMenu;

static uint32_t add_list(OwnMenu *m) {
    if (m->list_count == m->list_cap) {
        uint32_t cap = m->list_cap ? m->list_cap * 2u : 8u;
        OwnList *grown = realloc(m->lists, cap * sizeof *grown);
        if (!grown) return UINT32_MAX;
        m->lists = grown;
        m->list_cap = cap;
    }
    m->lists[m->list_count] = (OwnList){ 0 };
    return m->list_count++;
}

static bool add_item(OwnMenu *m, uint32_t list, OwnItem item) {
    OwnList *l = &m->lists[list];
    if (l->count == l->cap) {
        uint32_t cap = l->cap ? l->cap * 2u : 8u;
        OwnItem *grown = realloc(l->items, cap * sizeof *grown);
        if (!grown) return false;
        l->items = grown;
        l->cap = cap;
    }
    l->items[l->count++] = item;
    return true;
}

// Reads the nodes up to the end of `w` or of this submenu.
static void read_list(OwnMenu *m, uint32_t list, OwnWire *w, uint32_t depth) {
    if (depth >= MENUS_DEEP || list == UINT32_MAX) { w->bad = true; return; }
    while (!w->bad && w->at < w->end) {
        OwnItem item = { .tag = (uint8_t)wire_number(w, 1u), .flags = ITEM_ENABLED };
        if (item.tag == TAG_END) return;
        bool nested = item.tag == TAG_SUBMENU || item.tag == TAG_ROW || item.tag == TAG_LATER;
        switch (item.tag) {
            case TAG_ITEM:
                item.flags = (uint8_t)wire_number(w, 1u);
                item.id = wire_number(w, 4u);
                item.label = wire_words(w, 2u);
                if (item.flags & ITEM_KEY) { item.key = wire_number(w, 4u); item.mods = wire_number(w, 2u); }
                if (item.flags & ITEM_SYMBOL) item.symbol = wire_words(w, 2u);
                break;
            case TAG_LINE: break;
            case TAG_SUBMENU: item.label = wire_words(w, 2u); item.symbol = wire_words(w, 2u); break;
            case TAG_LATER:
                item.flags = (uint8_t)(wire_number(w, 1u) | ITEM_ENABLED);
                item.id = wire_number(w, 4u);
                item.label = wire_words(w, 2u);
                item.symbol = wire_words(w, 2u);
                break;
            case TAG_ROW: case TAG_HEADER: item.label = wire_words(w, 2u); break;
            case TAG_STANDARD: item.command = (uint8_t)wire_number(w, 1u); break;
            default: w->bad = true; break;
        }
        if (item.tag == TAG_ITEM || item.tag == TAG_LATER) {
            if (item.flags & ITEM_TINTED) item.tint = wire_ink(w);
            if (item.flags & ITEM_UNDER) item.under = wire_ink(w);
        }
        if (nested && !w->bad) {
            item.inside = add_list(m);
            read_list(m, item.inside, w, depth + 1u);
        }
        if (w->bad || !add_item(m, list, item)) { w->bad = true; return; }
    }
}

// Copies `bytes` and reads them into `list`.
static bool read_wire(OwnMenu *m, uint32_t list, const uint8_t *bytes, uint64_t len) {
    uint8_t **wires = realloc(m->wires, (m->wire_count + 1u) * sizeof *wires);
    if (!wires) return false;
    m->wires = wires;
    uint8_t *own = malloc((size_t)len + 1u);
    if (!own) return false;
    memcpy(own, bytes, (size_t)len);
    m->wires[m->wire_count++] = own;
    OwnWire w = { .at = own, .end = own + len };
    if (wire_number(&w, 1u) != 2u) return false; // MENU_WIRE_VERSION
    read_list(m, list, &w, 0u);
    return !w.bad;
}

static void free_menu(OwnMenu *m) {
    if (!m) return;
    for (uint32_t i = 0u; i < m->list_count; i++) free(m->lists[i].items);
    for (uint32_t i = 0u; i < m->wire_count; i++) free(m->wires[i]);
    free(m->lists);
    free(m->wires);
    free(m);
}

static OwnMenu *new_menu(uint32_t kind, uint32_t token, const uint8_t *bytes, uint64_t len) {
    OwnMenu *m = calloc(1u, sizeof *m);
    if (!m) return NULL;
    m->kind = kind;
    m->token = token;
    // List 0 stands for none.
    if (add_list(m) == UINT32_MAX || add_list(m) != 1u || !read_wire(m, 1u, bytes, len)) { free_menu(m); return NULL; }
    return m;
}

static const char *command_name(uint32_t command) {
    static const char *const names[] = { "Undo", "Redo", "Cut", "Copy", "Paste", "Select All", NULL, NULL, NULL, "Quit",
        "Close Window", "Minimize", "Maximize", "Full Screen" };
    return command >= 1u && command <= sizeof names / sizeof *names ? names[command - 1u] : NULL;
}
static OwnWords item_label(const OwnItem *item) {
    if (item->tag != TAG_STANDARD) return item->label;
    const char *name = command_name(item->command);
    return (OwnWords){ (const uint8_t *)name, name ? (uint32_t)strlen(name) : 0u };
}
// What macOS alone has is left out.
static bool item_shows(const OwnItem *item) { return item->tag != TAG_STANDARD || command_name(item->command) != NULL; }
static bool item_can(const OwnItem *item) {
    if (item->tag == TAG_ITEM) return (item->flags & ITEM_ENABLED) != 0u;
    return item->tag == TAG_SUBMENU || item->tag == TAG_LATER || item->tag == TAG_STANDARD;
}

// ---- Where everything is

static float item_height(const OwnItem *item) {
    if (!item_shows(item)) return 0.0f;
    return item->tag == TAG_LINE ? MENU_LINE : item->tag == TAG_ROW ? 32.0f : MENU_ROW;
}

static void size_level(LinuxShell *s, OwnMenu *m, OwnLevel *l) {
    const OwnList *list = &m->lists[l->list];
    float wide = 90.0f, tall = 0.0f;
    bool symbols = false;
    for (uint32_t i = 0u; i < list->count; i++) symbols = symbols || list->items[i].symbol.len != 0u;
    for (uint32_t i = 0u; i < list->count; i++) {
        const OwnItem *item = &list->items[i];
        OwnWords label = item_label(item);
        float w = item->tag == TAG_ROW ? (float)m->lists[item->inside].count * MENU_CELL + 12.0f
            : own_width(s, label.at, label.len, MENU_TEXT, 0u) + MENU_LEAD + (symbols ? 24.0f : 0.0f) + (item->inside ? 34.0f : 18.0f);
        if (w > wide) wide = w;
        tall += item_height(item);
    }
    float most_w = (float)s->w_pt - 16.0f, most_h = (float)s->h_pt - 16.0f;
    l->tall = tall + 2.0f * MENU_PAD;
    l->box.w = ceilf(fminf(fminf(wide + 2.0f * MENU_PAD, 520.0f), most_w));
    l->box.h = fminf(l->tall, most_h);
}

static void keep_inside(const LinuxShell *s, Box *b) {
    float w = (float)s->w_pt, h = (float)s->h_pt;
    b->x = roundf(fmaxf(8.0f, fminf(b->x, w - b->w - 8.0f)));
    b->y = roundf(fmaxf(8.0f, fminf(b->y, h - b->h - 8.0f)));
}

static Box item_box(const OwnMenu *m, const OwnLevel *l, uint32_t at) {
    const OwnList *list = &m->lists[l->list];
    float y = l->box.y + MENU_PAD - l->scroll;
    for (uint32_t i = 0u; i < at; i++) y += item_height(&list->items[i]);
    return (Box){ l->box.x + MENU_PAD, y, l->box.w - 2.0f * MENU_PAD, item_height(&list->items[at]) };
}

static int32_t item_under(const OwnMenu *m, const OwnLevel *l, float x, float y) {
    if (!box_has(l->box, x, y)) return -1;
    for (uint32_t i = 0u; i < m->lists[l->list].count; i++) if (box_has(item_box(m, l, i), x, y)) return (int32_t)i;
    return -1;
}

static uint32_t find_list(const OwnMenu *m, uint32_t id) {
    for (uint32_t i = 1u; id && i < m->list_count; i++) {
        for (uint32_t k = 0u; k < m->lists[i].count; k++) if (m->lists[i].items[k].id == id) return m->lists[i].items[k].inside;
    }
    return 1u;
}

// ---- Alerts

typedef struct OwnDialog {
    struct OwnDialog *next;
    uint8_t *wire;
    uint32_t token, count, hover, pressed, chosen;
    OwnWords title, text;
    struct { uint32_t role; OwnWords label; Box box; } buttons[ALERT_BUTTONS];
} OwnDialog;

static OwnDialog *read_alert(uint32_t token, const uint8_t *bytes, uint64_t len) {
    OwnDialog *d = calloc(1u, sizeof *d);
    uint8_t *own = d ? malloc((size_t)len + 1u) : NULL;
    if (!own) { free(d); return NULL; }
    memcpy(own, bytes, (size_t)len);
    d->wire = own;
    d->token = token;
    OwnWire w = { .at = own, .end = own + len };
    (void)wire_number(&w, 1u);
    d->title = wire_words(&w, 4u);
    d->text = wire_words(&w, 4u);
    while (!w.bad && w.at < w.end && d->count < ALERT_BUTTONS) {
        d->buttons[d->count].role = wire_number(&w, 1u) & 3u;
        d->buttons[d->count++].label = wire_words(&w, 4u);
    }
    if (w.bad || d->count == 0u) { free(d->wire); free(d); return NULL; }
    d->chosen = 1u;
    return d;
}

// ---- Answers

static void push_answer(LinuxShell *s, uint32_t kind, uint32_t choice, uint32_t token) {
    push(s, (HostEvent){ .kind = UI_INBOX_EV_MENU, .mods = kind, .a = (int32_t)choice, .b = (int32_t)token, .t_ns = mono_ns() });
}

static bool overlay_open(const LinuxShell *s) { return s->menu || s->dialog; }

// The app hears where the pointer went meanwhile, and that nothing is held any more.
static void overlay_closed(LinuxShell *s) {
    give_cursor(s);
    push_point(s, EV_MOVE, 0u, (double)s->at_x, (double)s->at_y);
    ui_linux_request_repaint(s);
}

static void close_menu(LinuxShell *s, uint32_t choice) {
    OwnMenu *m = s->menu;
    if (!m) return;
    s->menu = NULL;
    // The bar in a menu is only there to be chosen from.
    if (m->kind == UI_ANSWER_POPUP || choice) push_answer(s, m->kind, choice, m->token);
    free_menu(m);
    overlay_closed(s);
}

static void close_dialog(LinuxShell *s, uint32_t choice) {
    OwnDialog *d = s->dialog;
    if (!d) return;
    s->dialog = d->next;
    push_answer(s, UI_ANSWER_DIALOG, choice, d->token);
    free(d->wire);
    free(d);
    overlay_closed(s);
}

// Commands that macOS carries out itself are the keys that do the same here.
static void run_command(LinuxShell *s, uint32_t command) {
    static const char keys[] = { 'z', 'z', 'x', 'c', 'v', 'a' };
    if (command >= 1u && command <= sizeof keys) {
        push(s, (HostEvent){ .kind = EV_KEY, .mods = EV_MOD_PRIMARY | (command == 2u ? EV_MOD_SHIFT : 0u), .a = keys[command - 1u], .t_ns = mono_ns() });
    } else if (command == 10u || command == 11u) push(s, (HostEvent){ .kind = EV_QUIT, .t_ns = mono_ns() });
    else if (command == 12u) press_button(s, BUTTON_MINIMIZE);
    else if (command == 13u) maximize(s, !s->maximized);
    else if (command == 14u) (void)toggle_fullscreen(s);
}

static void open_level(LinuxShell *s, OwnMenu *m, uint32_t parent, uint32_t at) {
    OwnItem *item = &m->lists[m->levels[parent].list].items[at];
    if (!item->inside || item->tag == TAG_ROW || parent + 1u >= LEVELS) return;
    if (item->tag == TAG_LATER && item->id && !item->asked) {
        item->asked = true;
        push_answer(s, UI_ANSWER_LATER, item->id, m->token);
    }
    OwnLevel *l = &m->levels[parent + 1u];
    *l = (OwnLevel){ .list = item->inside, .lit = -1 };
    size_level(s, m, l);
    Box from = item_box(m, &m->levels[parent], at), over = m->levels[parent].box;
    l->box.x = over.x + over.w - 3.0f;
    if (l->box.x + l->box.w > (float)s->w_pt - 8.0f) l->box.x = fmaxf(8.0f, over.x - l->box.w + 3.0f);
    l->box.y = from.y - MENU_PAD;
    keep_inside(s, &l->box);
    m->depth = parent + 2u;
}

static void light(LinuxShell *s, OwnMenu *m, uint32_t level, int32_t at) {
    OwnLevel *l = &m->levels[level];
    if (l->lit == at) return;
    l->lit = at;
    m->depth = level + 1u;
    ui_linux_request_repaint(s);
}

// The symbol of a palette row under the pointer, or -1.
static int32_t cell_under(const OwnMenu *m, const OwnItem *row, Box box, float x) {
    float at = (x - box.x - 6.0f) / MENU_CELL;
    return at >= 0.0f && at < (float)m->lists[row->inside].count ? (int32_t)at : -1;
}

static void choose(LinuxShell *s, OwnMenu *m, uint32_t level, float x) {
    OwnLevel *l = &m->levels[level];
    if (l->lit < 0) return;
    OwnItem *item = &m->lists[l->list].items[l->lit];
    if (item->tag == TAG_ROW) {
        int32_t cell = cell_under(m, item, item_box(m, l, (uint32_t)l->lit), x);
        if (cell >= 0 && item_can(&m->lists[item->inside].items[cell])) close_menu(s, m->lists[item->inside].items[cell].id);
        return;
    }
    if (!item_can(item)) return;
    if (item->inside) {
        open_level(s, m, level, (uint32_t)l->lit);
        ui_linux_request_repaint(s);
    } else if (item->tag == TAG_STANDARD) {
        uint32_t command = item->command;
        close_menu(s, 0u);
        run_command(s, command);
    } else close_menu(s, item->id);
}

static void step_light(LinuxShell *s, OwnMenu *m, int32_t by) {
    uint32_t level = m->depth - 1u;
    OwnLevel *l = &m->levels[level];
    int32_t n = (int32_t)m->lists[l->list].count, at = l->lit;
    for (int32_t tried = 0; tried < n; tried++) {
        at = at < 0 ? (by > 0 ? 0 : n - 1) : (at + by + n) % n;
        const OwnItem *item = &m->lists[l->list].items[at];
        if (item_can(item) && item_shows(item)) break;
    }
    if (n == 0) return;
    light(s, m, level, at);
    // It scrolls into view.
    Box b = item_box(m, l, (uint32_t)at);
    float top = l->box.y + MENU_PAD, bottom = l->box.y + l->box.h - MENU_PAD;
    if (b.y < top) l->scroll -= top - b.y;
    if (b.y + b.h > bottom) l->scroll += b.y + b.h - bottom;
}

static void menu_key(LinuxShell *s, OwnMenu *m, int32_t key) {
    uint32_t level = m->depth - 1u;
    OwnLevel *l = &m->levels[level];
    if (key == UI_KEY_DOWN) step_light(s, m, 1);
    else if (key == UI_KEY_UP) step_light(s, m, -1);
    else if (key == 27) { if (level > 0u) { m->depth--; ui_linux_request_repaint(s); } else close_menu(s, 0u); }
    else if (key == UI_KEY_LEFT && level > 0u) { m->depth--; ui_linux_request_repaint(s); }
    else if (key == 13 || key == 32 || key == UI_KEY_RIGHT) {
        if (l->lit < 0) return;
        bool nested = m->lists[l->list].items[l->lit].inside != 0u;
        if (key == UI_KEY_RIGHT && !nested) return;
        choose(s, m, level, -1.0f);
        if (nested && s->menu == m && m->depth == level + 2u) step_light(s, m, 1);
    }
}

// Typing goes to the next item that begins with the letter.
static void menu_letter(LinuxShell *s, OwnMenu *m, uint32_t letter) {
    OwnLevel *l = &m->levels[m->depth - 1u];
    const OwnList *list = &m->lists[l->list];
    if (letter >= 'A' && letter <= 'Z') letter += 32u;
    for (uint32_t i = 1u; i <= list->count; i++) {
        uint32_t at = ((uint32_t)(l->lit + (int32_t)i) + list->count) % list->count;
        OwnWords label = item_label(&list->items[at]);
        uint32_t first = label.len ? label.at[0] : 0u;
        if (first >= 'A' && first <= 'Z') first += 32u;
        if (first == letter && item_can(&list->items[at])) { light(s, m, m->depth - 1u, (int32_t)at); return; }
    }
}

static bool menu_event(LinuxShell *s, OwnMenu *m, const HostEvent *ev) {
    float x = s->at_x, y = s->at_y;
    if (ev->kind == EV_KEY) { menu_key(s, m, ev->a); return true; }
    if (ev->kind == EV_TEXT) { menu_letter(s, m, (uint32_t)ev->b); return true; }
    if (ev->kind == EV_BLUR) { close_menu(s, 0u); return true; }
    // The deepest one under the pointer.
    uint32_t level = m->depth;
    while (level > 0u && !box_has(m->levels[level - 1u].box, x, y)) level--;
    if (ev->kind == EV_SCROLL) {
        if (level == 0u) return true;
        OwnLevel *l = &m->levels[level - 1u];
        float room = fmaxf(0.0f, l->tall - l->box.h);
        l->scroll = fmaxf(0.0f, fminf(room, l->scroll - (float)ev->b / 16.0f));
        ui_linux_request_repaint(s);
        return true;
    }
    if (hypotf(x - m->from_x, y - m->from_y) > 4.0f) m->moved = true;
    if (level == 0u) {
        if (ev->kind == EV_DOWN) close_menu(s, 0u);
        return true;
    }
    OwnLevel *l = &m->levels[level - 1u];
    int32_t at = item_under(m, l, x, y);
    if (at >= 0 && !item_can(&m->lists[l->list].items[at]) && m->lists[l->list].items[at].tag != TAG_ROW) at = -1;
    if (ev->kind == EV_MOVE) {
        if (!m->moved) return true;
        if (at != l->lit) {
            light(s, m, level - 1u, at);
            if (at >= 0) open_level(s, m, level - 1u, (uint32_t)at);
        } else if (at >= 0 && m->lists[l->list].items[at].tag == TAG_ROW) ui_linux_request_repaint(s);
        return true;
    }
    if (ev->kind == EV_DOWN) { m->moved = true; light(s, m, level - 1u, at); return true; }
    if (m->moved && at >= 0) {
        l->lit = at;
        choose(s, m, level - 1u, x);
    }
    return true;
}

static bool dialog_event(LinuxShell *s, OwnDialog *d, const HostEvent *ev) {
    if (ev->kind == EV_KEY) {
        if (ev->a == 13 || ev->a == 32) close_dialog(s, d->chosen);
        else if (ev->a == 27) {
            for (uint32_t i = 0u; i < d->count; i++) if (d->buttons[i].role == 1u) { close_dialog(s, i + 1u); return true; }
        } else if (ev->a == 9) {
            d->chosen = (ev->mods & EV_MOD_SHIFT) ? (d->chosen + d->count - 2u) % d->count + 1u : d->chosen % d->count + 1u;
            ui_linux_request_repaint(s);
        }
        return true;
    }
    if (ev->kind != EV_MOVE && ev->kind != EV_DOWN && ev->kind != EV_UP) return ev->kind != EV_BLUR;
    uint32_t over = 0u;
    for (uint32_t i = 0u; i < d->count; i++) if (box_has(d->buttons[i].box, s->at_x, s->at_y)) over = i + 1u;
    uint32_t pressed = d->pressed;
    if (ev->kind == EV_DOWN) d->pressed = over;
    if (ev->kind == EV_UP) d->pressed = 0u;
    if (over != d->hover || pressed != d->pressed) { d->hover = over; ui_linux_request_repaint(s); }
    if (ev->kind == EV_UP && over && over == pressed) close_dialog(s, over);
    return true;
}

static bool overlay_event(LinuxShell *s, const HostEvent *ev) {
    return s->menu ? menu_event(s, s->menu, ev) : dialog_event(s, s->dialog, ev);
}

// ---- The chords of the menu bar, and F10, which opens the bar as a menu

// A key of ui.tokens as HostEvent has it.
static uint32_t host_key(uint32_t code) {
    static const uint16_t moved[] = { 0xF727, 0xF728, 0xF702, 0xF703, 0xF700, 0xF701, 0xF72C, 0xF72D, 0xF729, 0xF72B };
    if (code >= 57348u && code < 57358u) return moved[code - 57348u];
    if (code >= 57364u && code < 57376u) return 0xF704u + code - 57364u;
    return code;
}
static uint32_t host_mods(uint32_t mods) {
    return ((mods & 8u) ? EV_MOD_PRIMARY : 0u) | ((mods & 1u) ? EV_MOD_SHIFT : 0u) | ((mods & 2u) ? EV_MOD_ALT : 0u) | ((mods & 4u) ? EV_MOD_SUPER : 0u);
}

static void place_menu(LinuxShell *s, OwnMenu *m, float x, float y) {
    OwnLevel *l = &m->levels[0];
    l->box.x = x;
    l->box.y = y;
    keep_inside(s, &l->box);
    m->from_x = s->at_x;
    m->from_y = s->at_y;
    s->menu = m;
    take_cursor(s, UI_CURSOR_DEFAULT);
    ui_linux_request_repaint(s);
}

static bool bar_event(LinuxShell *s, const HostEvent *ev) {
    if (!s->bar) return false;
    uint32_t mods = ev->mods & (EV_MOD_PRIMARY | EV_MOD_SHIFT | EV_MOD_ALT | EV_MOD_SUPER), key = (uint32_t)ev->a;
    if (key == UI_KEY_F10 && mods == 0u) {
        OwnMenu *m = new_menu(UI_ANSWER_BAR, s->bar->token, s->bar->wires[0], s->bar->first_len);
        if (!m) return false;
        m->levels[0] = (OwnLevel){ .list = 1u, .lit = -1 };
        m->depth = 1u;
        size_level(s, m, &m->levels[0]);
        place_menu(s, m, 12.0f, TITLE_BAR - 6.0f);
        return true;
    }
    if (mods == 0u || mods == EV_MOD_SHIFT) return false;
    for (uint32_t i = 0u; i < s->own_key_n; i++) if (s->own_keys[i] == (key | mods << 24)) return false;
    for (uint32_t i = 1u; i < s->bar->list_count; i++) {
        for (uint32_t k = 0u; k < s->bar->lists[i].count; k++) {
            const OwnItem *item = &s->bar->lists[i].items[k];
            if (item->tag != TAG_ITEM || !(item->flags & ITEM_KEY) || !(item->flags & ITEM_ENABLED)) continue;
            if (host_key(item->key) != key || host_mods(item->mods) != mods) continue;
            push_answer(s, UI_ANSWER_BAR, item->id, s->bar->token);
            return true;
        }
    }
    return false;
}

// ---- Drawing

typedef struct { uint32_t back, line, text, faint, red, dim; } OwnTones;
static OwnTones own_tones(const LinuxShell *s) {
    if (s->theme_light) return (OwnTones){ 0xFAFAFAFFu, 0x00000026u, 0x000000D8u, 0x00000073u, 0xE02020FFu, 0x00000033u };
    return (OwnTones){ 0x2D2D2FFFu, 0xFFFFFF2Eu, 0xFFFFFFDEu, 0xFFFFFF73u, 0xFF5A52FFu, 0x00000073u };
}

static void own_card(Box b, float radius, OwnTones t, uint32_t band) {
    QuadInst *card = own_quad(b, radius, t.back, band);
    card->shadow = (blood_f16x4){ 12, 5, 0, (_Float16)0.32f };
    own_border(card, 0.5f, t.line);
}

static void draw_symbol(const OwnItem *item, Box at, uint32_t ink, bool lit, uint32_t band) {
    OwnWords name = item->symbol;
    if (name.len == 0u) return;
    if (name.at[0] == '+') { own_icon(at, name.at + 1, name.len - 1u, 15.0f, ink, true, band); return; }
    if (item->flags & ITEM_UNDER) {
        uint8_t part[160];
        if (name.len + 6u >= sizeof part) return;
        memcpy(part, name.at, name.len);
        memcpy(part + name.len, ".back", 5u);
        own_icon(at, part, name.len + 5u, 15.0f, lit ? ink : item->under, false, band);
        memcpy(part + name.len, ".front", 6u);
        own_icon(at, part, name.len + 6u, 15.0f, lit ? ink : item->tint, false, band);
        return;
    }
    own_icon(at, name.at, name.len, 13.0f, !lit && (item->flags & ITEM_TINTED) ? item->tint : ink, false, band);
}

static void draw_level(LinuxShell *s, const OwnMenu *m, uint32_t level, OwnTones t) {
    const OwnLevel *l = &m->levels[level];
    const OwnList *list = &m->lists[l->list];
    uint32_t band = BAND_MENU + 2u * level;
    own_card(l->box, 9.0f, t, band);
    bool symbols = false;
    for (uint32_t i = 0u; i < list->count; i++) symbols = symbols || list->items[i].symbol.len != 0u;
    for (uint32_t i = 0u; i < list->count; i++) {
        const OwnItem *item = &list->items[i];
        Box b = item_box(m, l, i);
        if (b.h == 0.0f || b.y < l->box.y + MENU_PAD - 1.0f || b.y + b.h > l->box.y + l->box.h - MENU_PAD + 1.0f) continue;
        if (item->tag == TAG_LINE) {
            (void)own_quad((Box){ b.x + 8.0f, b.y + 5.0f, b.w - 16.0f, 1.0f }, 0.0f, t.line, band);
            continue;
        }
        if (item->tag == TAG_ROW) {
            const OwnList *cells = &m->lists[item->inside];
            for (uint32_t c = 0u; c < cells->count; c++) {
                Box cell = { b.x + 6.0f + (float)c * MENU_CELL, b.y + 2.0f, MENU_CELL, 28.0f };
                bool over = box_has(cell, s->at_x, s->at_y);
                if (over || (cells->items[c].flags & ITEM_CHECKED)) (void)own_quad((Box){ cell.x + 1.0f, cell.y, 28.0f, 28.0f }, 6.0f, over ? t.line : t.line & 0xFFFFFF1Cu, band);
                draw_symbol(&cells->items[c], cell, t.text, false, band);
            }
            continue;
        }
        bool lit = (int32_t)i == l->lit && item_can(item);
        if (lit) (void)own_quad(b, 5.0f, 0x007AFFFFu, band);
        uint32_t ink = lit ? 0xFFFFFFFFu : !item_can(item) ? t.faint : (item->flags & ITEM_DESTRUCTIVE) ? t.red : t.text;
        OwnWords label = item_label(item);
        if (item->tag == TAG_HEADER) {
            own_text((Box){ b.x + 8.0f, b.y, b.w - 12.0f, b.h }, label.at, label.len, 11.0f, 2u, ALIGN_LEFT, t.faint, band);
            continue;
        }
        if (item->tag == TAG_ITEM && (item->flags & ITEM_CHECKED)) own_symbol((Box){ b.x + 4.0f, b.y, 16.0f, b.h }, "checkmark", 11.0f, ink, band);
        float x = b.x + MENU_LEAD - MENU_PAD + 3.0f;
        if (symbols) { draw_symbol(item, (Box){ x, b.y, 18.0f, b.h }, ink, lit, band); x += 24.0f; }
        own_text((Box){ x, b.y, b.x + b.w - x - (item->inside ? 20.0f : 6.0f), b.h }, label.at, label.len, MENU_TEXT, 0u, ALIGN_LEFT, ink, band);
        if (item->inside) own_symbol((Box){ b.x + b.w - 19.0f, b.y, 14.0f, b.h }, "chevron.right", 10.0f, ink, band);
    }
}

// The bytes of `words` that fit into one line of `wide` points, whole words where it can.
static uint32_t line_bytes(LinuxShell *s, OwnWords words, float size, uint32_t face, float wide) {
    uint32_t fits = 0u;
    for (uint32_t i = 0u; i <= words.len; i++) {
        bool end = i == words.len, stop = end || words.at[i] == ' ' || words.at[i] == '\n';
        if (!stop) continue;
        if (fits && own_width(s, words.at, i, size, face) > wide) return fits;
        fits = i;
        if (end || words.at[i] == '\n') return fits;
    }
    return fits;
}

// Draws or only measures. Answers the height.
static float draw_words(LinuxShell *s, OwnWords words, Box at, float size, uint32_t face, float row, uint32_t ink, uint32_t band, bool draw) {
    float y = 0.0f;
    while (words.len) {
        uint32_t n = line_bytes(s, words, size, face, at.w);
        if (draw) own_text((Box){ at.x, at.y + y, at.w, row }, words.at, n, size, face, ALIGN_CENTER, ink, band);
        y += row;
        uint32_t skip = n < words.len ? n + 1u : n;
        words.at += skip;
        words.len -= skip;
    }
    return y;
}

static void draw_dialog(LinuxShell *s, OwnDialog *d, OwnTones t) {
    uint32_t band = BAND_MENU;
    float wide = 280.0f, inner = wide - 32.0f;
    float title = draw_words(s, d->title, (Box){ .w = inner }, 13.0f, 3u, 17.0f, 0u, 0u, false);
    float text = draw_words(s, d->text, (Box){ .w = inner }, 11.0f, 0u, 15.0f, 0u, 0u, false);
    bool side = d->count == 2u;
    for (uint32_t i = 0u; side && i < d->count; i++) side = own_width(s, d->buttons[i].label.at, d->buttons[i].label.len, 13.0f, 0u) < inner / 2.0f - 24.0f;
    float rows = side ? 1.0f : (float)d->count, tall = 20.0f + title + (text > 0.0f ? 6.0f + text : 0.0f) + 16.0f + rows * 36.0f + 10.0f;
    (void)own_quad((Box){ 0.0f, 0.0f, (float)s->w_pt, (float)s->h_pt }, 0.0f, t.dim, band);
    Box b = { roundf(((float)s->w_pt - wide) / 2.0f), roundf(fmaxf(8.0f, ((float)s->h_pt - tall) * 0.4f)), wide, tall };
    band++;
    own_card(b, 16.0f, t, band);
    float y = b.y + 20.0f;
    y += draw_words(s, d->title, (Box){ b.x + 16.0f, y, inner, 0.0f }, 13.0f, 3u, 17.0f, t.text, band, true);
    if (text > 0.0f) y += 6.0f + draw_words(s, d->text, (Box){ b.x + 16.0f, y + 6.0f, inner, 0.0f }, 11.0f, 0u, 15.0f, t.text, band, true);
    y += 16.0f;
    for (uint32_t i = 0u; i < d->count; i++) {
        // The default one is on the right, or on top.
        Box at = side ? (Box){ b.x + 16.0f + (i == 0u ? inner / 2.0f + 4.0f : 0.0f), y, inner / 2.0f - 4.0f, 30.0f }
            : (Box){ b.x + 16.0f, y + (float)i * 36.0f, inner, 30.0f };
        d->buttons[i].box = at;
        bool main = i + 1u == d->chosen, red = d->buttons[i].role == 2u;
        uint32_t fill = main ? (red ? 0xE5342BFFu : 0x007AFFFFu) : t.line & 0xFFFFFF22u;
        (void)own_quad(at, 8.0f, fill, band);
        if (d->hover == i + 1u) (void)own_quad(at, 8.0f, d->pressed == i + 1u ? 0x00000030u : 0x80808026u, band);
        own_text(at, d->buttons[i].label.at, d->buttons[i].label.len, 13.0f, 1u, ALIGN_CENTER, main ? 0xFFFFFFFFu : red ? t.red : t.text, band);
    }
}

static void draw_overlay(LinuxShell *s) {
    OwnTones t = own_tones(s);
    if (s->dialog) draw_dialog(s, s->dialog, t);
    if (s->menu) for (uint32_t i = 0u; i < s->menu->depth; i++) draw_level(s, s->menu, i, t);
}

// files_linux.inc
static void free_answers(LinuxShell *s);

static void free_overlay(LinuxShell *s) {
    free_answers(s);
    free_menu(s->menu);
    free_menu(s->bar);
    s->menu = s->bar = NULL;
    while (s->dialog) {
        OwnDialog *d = s->dialog;
        s->dialog = d->next;
        free(d->wire);
        free(d);
    }
}

// ---- What the app calls

uint64_t blood_ui_set_own_keys(uint64_t host, const uint32_t *keys, uint64_t n) {
    BORROW_SHELL(s, host);
    if (!s || n > sizeof s->own_keys / sizeof *s->own_keys || (n > 0uLL && !keys)) return 0uLL;
    if (n > 0uLL) memcpy(s->own_keys, keys, (size_t)n * sizeof *keys);
    s->own_key_n = (uint32_t)n;
    return 1uLL;
}

uint64_t blood_ui_popup_menu(uint64_t host, uint64_t token, uint64_t style, float x, float y, float w, float h, const uint8_t *bytes, uint64_t len) {
    BORROW_SHELL(s, host);
    (void)w;
    if (!s || s->dead || s->kind == UI_SURFACE_HEADLESS || !bytes || s->menu) return 0uLL;
    OwnMenu *m = new_menu(UI_ANSWER_POPUP, (uint32_t)token, bytes, len);
    if (!m) return 0uLL;
    m->levels[0] = (OwnLevel){ .list = 1u, .lit = -1 };
    m->depth = 1u;
    size_level(s, m, &m->levels[0]);
    uint32_t how = (uint32_t)style & 0xFFu;
    if (how == 2u || how == 3u) {
        // Over the control, with the checked item or the item `style >> 8` on top of its words.
        const OwnList *list = &m->lists[1];
        uint32_t at = 0u;
        bool symbols = false;
        for (uint32_t i = 0u; i < list->count; i++) {
            symbols = symbols || list->items[i].symbol.len != 0u;
            if (how == 2u ? (list->items[i].flags & ITEM_CHECKED) && list->items[i].tag == TAG_ITEM : list->items[i].id == (uint32_t)(style >> 8)) at = i;
        }
        Box over = list->count ? item_box(m, &m->levels[0], at) : (Box){ 0 };
        x -= MENU_LEAD + 3.0f + (symbols ? 24.0f : 0.0f) - (how == 2u ? 8.0f : 0.0f);
        y += h / 2.0f - over.y - over.h / 2.0f;
    }
    place_menu(s, m, x, y);
    return 1uLL;
}

uint64_t blood_ui_pick_menu_item(uint64_t host, uint64_t id) {
    BORROW_SHELL(s, host);
    if (!s || !s->menu) return 0uLL;
    close_menu(s, (uint32_t)id);
    return 1uLL;
}

static uint64_t fill_menu(LinuxShell *s, uint32_t token, const uint8_t *bytes, uint64_t len) {
    OwnMenu *m = s->menu;
    if (!m || m->token != token || len < 4uLL) return 0uLL;
    OwnWire w = { .at = bytes, .end = bytes + len };
    uint32_t list = find_list(m, wire_number(&w, 4u));
    if (list == 0u) return 0uLL;
    m->lists[list].count = 0u;
    if (!read_wire(m, list, bytes + 4, len - 4uLL)) return 0uLL;
    for (uint32_t i = 0u; i < m->depth; i++) {
        OwnLevel *l = &m->levels[i];
        if (l->list != list) continue;
        l->lit = -1;
        m->depth = i + 1u;
        size_level(s, m, l);
        keep_inside(s, &l->box);
    }
    ui_linux_request_repaint(s);
    return 1uLL;
}

// files_linux.inc
static void open_files(LinuxShell *s, uint64_t host, uint32_t token, const uint8_t *bytes, uint64_t len, bool photos);

uint64_t blood_ui_ask(uint64_t host, uint64_t kind, uint64_t token, const uint8_t *bytes, uint64_t len) {
    BORROW_SHELL(s, host);
    if (!s || s->dead || s->kind == UI_SURFACE_HEADLESS || !bytes) return 0uLL;
    if (kind == UI_ASK_SHEET) return len == 1uLL;
    if (kind == UI_ASK_FILL) return fill_menu(s, (uint32_t)token, bytes, len);
    if (kind == UI_ASK_BAR) {
        OwnMenu *bar = new_menu(UI_ANSWER_BAR, (uint32_t)token, bytes, len);
        if (!bar) return 0uLL;
        bar->first_len = len;
        free_menu(s->bar);
        s->bar = bar;
        return 1uLL;
    }
    if (kind == UI_ASK_FILES || kind == UI_ASK_PHOTOS) {
        open_files(s, host, (uint32_t)token, bytes, len, kind == UI_ASK_PHOTOS);
        return 1uLL;
    }
    if (kind != UI_ASK_ALERT) return 0uLL;
    OwnDialog *d = read_alert((uint32_t)token, bytes, len);
    if (!d) { push_answer(s, UI_ANSWER_DIALOG, 0u, (uint32_t)token); return 0uLL; }
    OwnDialog **last = &s->dialog;
    while (*last) last = &(*last)->next;
    *last = d;
    take_cursor(s, UI_CURSOR_DEFAULT);
    ui_linux_request_repaint(s);
    return 1uLL;
}
