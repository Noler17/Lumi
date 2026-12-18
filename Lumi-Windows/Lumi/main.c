#include "raylib.h"
#include "pet.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

enum { PET_SIZE = 128, PANEL_WIDTH = 344, PANEL_HEIGHT = 376 };

typedef struct {
    bool pressed;
    bool dragging;
    Vector2 start;
    Vector2 grabOffset;
    Vector2 lastLocal;
} PetGesture;

typedef struct {
    Vector2 position;
    double clock;
    double changeAt;
    int direction;
    bool walking;
    bool reduced;
} Motion;

typedef enum { MAGIC_NONE, MAGIC_HEARTS, MAGIC_SPARK, MAGIC_LEAVES, MAGIC_STAR } Magic;

typedef struct {
    const char *message;
    Mood face;
    Magic magic;
    double start;
    double end;
} Reaction;

typedef enum {
    VIEW_PET, VIEW_MENU, VIEW_STATS, VIEW_GAMES, VIEW_TIC,
    VIEW_GUESS, VIEW_HANDS, VIEW_MEMORY, VIEW_SAVE
} Screen;
typedef enum {
    ACTION_NONE, ACTION_FEED, ACTION_PLAY, ACTION_SLEEP, ACTION_STATS,
    ACTION_GAMES, ACTION_EXIT, ACTION_BACK, ACTION_TIC, ACTION_GUESS, ACTION_HANDS,
    ACTION_MEMORY, ACTION_CELL, ACTION_REPLAY, ACTION_SUBMIT, ACTION_HAND, ACTION_RETRY, ACTION_SKIP
} Action;

typedef struct {
    Rectangle bounds;
    const char *label;
    Action action;
    bool enabled;
} PanelButton;

typedef struct {
    PanelButton items[18];
    int count;
} PanelButtons;

typedef struct {
    Screen screen;
    Rectangle work;
    Vector2 scale;
    Vector2 petOrigin;
    float panelScale;
    int monitorWidth;
    int monitorHeight;
    double displayCheckAt;
    int focused;
    int pressed;
    bool paused;
    bool demo;
    bool close;
    bool done;
    double clock;
    double careUntil;
    CareAction care;
    RoundResult round;
    TicTacToe tic;
    GuessGame guess;
    MemoryGame memory;
    Hand playerHand;
    Hand petHand;
    char guessInput[GUESS_INPUT_SIZE];
    int guessLength;
    int extraGuessChars;
    int memoryFocus;
    bool guessInvalid;
    double resultTime;
    double lastSave;
    double demoStarted;
    double normalLastAffection;
    char saveDirectory[1024];
    SaveStore save;
    Screen resume;
    Stats snapshot;
    SaveResult saveError;
    bool saveForExit;
    bool saveReadOnly;
    Pet pet;
    Pet normal;
    PetGesture gesture;
    Motion motion;
    ClickHistory history;
    Reaction reaction;
} App;

// Use raylib's primary-monitor placement rule with a window that is still hidden.
static Vector2 ProbePlacement(int width, int height)
{
    SetWindowSize(width, height);
    SetWindowMonitor(0);
    return GetWindowPosition();
}

// Recover the work area by observing where raylib anchors and centers windows.
static bool MeasureWorkArea(Rectangle *area)
{
    int monitorWidth = GetMonitorWidth(0);
    int monitorHeight = GetMonitorHeight(0);
    if (monitorWidth <= PET_SIZE || monitorHeight <= PET_SIZE) return false;

    // An oversized window goes to the work-area origin. A small one is centered.
    Vector2 origin = ProbePlacement(monitorWidth, monitorHeight);
    Vector2 centered = ProbePlacement(PET_SIZE, PET_SIZE);
    int width = 2*((int)(centered.x - origin.x) + PET_SIZE/2);
    int height = 2*((int)(centered.y - origin.y) + PET_SIZE/2);
    if (width <= PET_SIZE || height <= PET_SIZE) return false;

    // Centering rounds down. If this even size still centers, add the missing pixel.
    if (ProbePlacement(width, PET_SIZE).y != origin.y) width++;
    if (ProbePlacement(PET_SIZE, height).x != origin.x) height++;
    *area = (Rectangle){ origin.x, origin.y, (float)width, (float)height };
    return width <= monitorWidth && height <= monitorHeight;
}

// First show has its own focus setting, separate from creation of a raylib window.
static void ShowOverlay(void)
{
    ClearWindowState(FLAG_WINDOW_UNFOCUSED);
    SetWindowState(FLAG_WINDOW_UNFOCUSED);
    ClearWindowState(FLAG_WINDOW_HIDDEN);
}

// The pet's ground is the bottom of the usable desktop, above the taskbar.
static float GroundY(Rectangle area)
{
    return fmaxf(area.y, area.y + area.height - GetRenderHeight());
}

// Restrict the whole window to the measured work area, including during drag.
static Vector2 ClampWindow(Vector2 position, Rectangle area)
{
    float right = area.x + area.width - GetRenderWidth();
    position.x = fmaxf(area.x, fminf(position.x, right));
    position.y = fmaxf(area.y, fminf(position.y, GroundY(area)));
    return position;
}

// Allow grabbing the head or torso, keeping the surrounding margins inactive.
static bool OverPet(Vector2 local)
{
    return CheckCollisionPointCircle(local, (Vector2){64, 60}, 27) ||
           CheckCollisionPointCircle(local, (Vector2){64, 90}, 20);
}

// A short inside release counts as one click. A drag stays a drag until release.
static bool UpdateGesture(PetGesture *gesture, Rectangle area, Vector2 scale)
{
    // High-DPI raylib mouse positions are logical. Convert only for desktop motion.
    Vector2 logical = GetMousePosition();
    Vector2 local = { roundf(logical.x*scale.x), roundf(logical.y*scale.y) };
    Vector2 origin = GetWindowPosition();
    Vector2 cursor = { origin.x + local.x, origin.y + local.y };
    bool released = IsMouseButtonReleased(MOUSE_BUTTON_LEFT);
    if (gesture->pressed && !IsWindowFocused()) {
        gesture->pressed = false;
        gesture->dragging = false;
        puts("Gesture cancelled on focus loss.");
        return false;
    }
    if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT) && OverPet(logical)) {
        gesture->pressed = true;
        gesture->dragging = false;
        gesture->start = cursor;
        gesture->grabOffset = local;
        gesture->lastLocal = local;
    }
    if (!gesture->pressed) return false;

    // Sample movement before moving our window so the drag threshold is stable.
    bool moved = local.x != gesture->lastLocal.x || local.y != gesture->lastLocal.y;
    if (moved) {
        float dx = (cursor.x - gesture->start.x)/scale.x;
        float dy = (cursor.y - gesture->start.y)/scale.y;
        if (!gesture->dragging && dx*dx + dy*dy >= 25.0f) {
            gesture->dragging = true;
            printf("Drag began at %.2f logical pixels.\n", sqrtf(dx*dx + dy*dy));
        }
        if (gesture->dragging) {
            Vector2 target = { cursor.x - gesture->grabOffset.x, cursor.y - gesture->grabOffset.y };
            Vector2 bounded = ClampWindow(target, area);
            if (bounded.x != origin.x || bounded.y != origin.y) {
                SetWindowPosition((int)bounded.x, (int)bounded.y);
            }
        }
        gesture->lastLocal = local;
    }

    if (released || !IsMouseButtonDown(MOUSE_BUTTON_LEFT)) {
        bool petted = released && !gesture->dragging && OverPet(logical);
        gesture->pressed = false;
        gesture->dragging = false;
        return petted;
    }
    return false;
}

// Draw a two-circle crescent one row at a time, leaving the cutout clear.
static void DrawCrescent(int centerX, int centerY, int radius, int direction, Color color)
{
    int cutoutRadius = radius*32/38;

    for (int dy = -radius; dy <= radius; dy++) {
        int halfWidth = (int)sqrtf((float)(radius*radius - dy*dy));
        int left = centerX - halfWidth;
        int right = centerX + halfWidth;
        int cutoutY = dy + radius*11/38;
        int y = centerY + dy;

        if (cutoutY < -cutoutRadius || cutoutY > cutoutRadius) {
            DrawRectangle(left, y, right - left + 1, 1, color);
            continue;
        }

        int cutoutHalf = (int)sqrtf((float)(cutoutRadius*cutoutRadius - cutoutY*cutoutY));
        int cutoutCenter = centerX + direction*radius*15/38;
        int cutoutLeft = cutoutCenter - cutoutHalf;
        int cutoutRight = cutoutCenter + cutoutHalf;
        if (cutoutLeft > right) cutoutLeft = right + 1;
        if (cutoutRight < left) cutoutRight = left - 1;

        // Paint only the pieces of this row outside the inner circle.
        if (cutoutLeft > left) DrawRectangle(left, y, cutoutLeft - left, 1, color);
        if (cutoutRight < right) DrawRectangle(cutoutRight + 1, y, right - cutoutRight, 1, color);
    }
}

static const Color ink = {43, 35, 65, 255};
static const Color violet = {126, 102, 177, 255};
static const Color lavender = {177, 156, 222, 255};
static const Color mint = {154, 245, 218, 255};
static const Color pale = {246, 230, 235, 255};

// Mirror all horizontal offsets around the same paw anchor.
static int FoxX(int x, int direction)
{
    return 64 + (x - 64)*direction;
}

// Mirror an ear and keep its triangle vertices in the correct drawing order.
static void DrawEar(Vector2 outer, Vector2 tip, Vector2 inner, int direction, Color color)
{
    outer.x = (float)FoxX((int)outer.x, direction);
    tip.x = (float)FoxX((int)tip.x, direction);
    inner.x = (float)FoxX((int)inner.x, direction);
    if (direction > 0) DrawTriangle(outer, inner, tip, color);
    else DrawTriangle(outer, tip, inner, color);
}

// Build one fox from layers. The foot baseline stays in the same window position.
static void DrawFox(int direction, bool sleeping, bool blink, int stride, Mood face, bool chew)
{
    int headDrop = sleeping ? 15 : abs(stride)/2;
    int bodyY = sleeping ? 91 : 86;
    int headY = 61 + headDrop;

    // Tail and wings sit behind the torso and face.
    DrawEllipse(FoxX(34, direction), 89, 24, 14, ink);
    DrawEllipse(FoxX(34, direction), 88, 21, 11, violet);
    DrawEllipse(FoxX(20, direction), 87, 8, 8, pale);
    DrawEllipse(FoxX(92, direction), bodyY - 9, 19, 10, ink);
    DrawEllipse(FoxX(93, direction), bodyY - 9, 16, 7, mint);
    DrawEllipse(FoxX(41, direction), bodyY - 10, 19, 13, ink);
    DrawEllipse(FoxX(40, direction), bodyY - 11, 15, 9, mint);
    DrawEllipse(FoxX(34, direction), bodyY - 13, 8, 4, (Color){211, 255, 242, 255});

    DrawEllipse(FoxX(63, direction), bodyY, 30, sleeping ? 18 : 25, ink);
    DrawEllipse(FoxX(63, direction), bodyY - 1, 27, sleeping ? 15 : 22, violet);
    DrawEllipse(FoxX(76, direction), bodyY + 4, 13, 13, pale);
    DrawEllipse(FoxX(51 + stride, direction), 105, 11, 6, ink);
    DrawEllipse(FoxX(82 - stride, direction), 105, 10, 6, ink);
    DrawEllipse(FoxX(51 + stride, direction), 104, 8, 4, lavender);
    DrawEllipse(FoxX(82 - stride, direction), 104, 7, 4, lavender);

    // Dark edges separate both ears and the head from light windows.
    DrawEar((Vector2){43, 57 + headDrop}, (Vector2){38, 19 + headDrop},
            (Vector2){68, 49 + headDrop}, direction, ink);
    DrawEar((Vector2){47, 53 + headDrop}, (Vector2){43, 28 + headDrop},
            (Vector2){61, 48 + headDrop}, direction, lavender);
    DrawEar((Vector2){71, 53 + headDrop}, (Vector2){97, 17 + headDrop},
            (Vector2){98, 61 + headDrop}, direction, ink);
    DrawEar((Vector2){79, 51 + headDrop}, (Vector2){94, 27 + headDrop},
            (Vector2){94, 54 + headDrop}, direction, lavender);
    DrawEllipse(FoxX(68, direction), headY, 32, 24, ink);
    DrawEllipse(FoxX(68, direction), headY - 1, 29, 21, lavender);
    DrawEllipse(FoxX(76, direction), headY + 10, 22, 11, pale);
    DrawCrescent(FoxX(68, direction), headY - 13, 7, direction, ink);
    DrawCrescent(FoxX(68, direction), headY - 13, 5, direction, mint);

    if (sleeping || blink) {
        DrawRectangle(FoxX(55, direction) - 4, headY + 1, 8, 2, ink);
        DrawRectangle(FoxX(83, direction) - 4, headY + 1, 8, 2, ink);
    } else {
        DrawEllipse(FoxX(55, direction), headY + 1, 4, 6, ink);
        DrawEllipse(FoxX(83, direction), headY + 1, 4, 6, ink);
        DrawCircle(FoxX(56, direction), headY - 1, 1, pale);
        DrawCircle(FoxX(84, direction), headY - 1, 1, pale);
    }
    if (face == MOOD_ANNOYED || face == MOOD_HUNGRY || face == MOOD_TIRED ||
        face == MOOD_LONELY) {
        int slope = face == MOOD_ANNOYED ? 5 : -3;
        DrawLine(FoxX(50, direction), headY - 10, FoxX(60, direction), headY - 10 + slope, ink);
        DrawLine(FoxX(78, direction), headY - 10 + slope, FoxX(88, direction), headY - 10, ink);
    }
    DrawEllipse(FoxX(73, direction), headY + (chew ? 13 : 10), 4, chew ? 5 : 3, ink);
    if (!chew && !sleeping && (face == MOOD_COMFORTABLE || face == MOOD_AFFECTIONATE)) {
        DrawLine(FoxX(73, direction), headY + 14, FoxX(77, direction), headY + 16, ink);
        DrawLine(FoxX(77, direction), headY + 16, FoxX(81, direction), headY + 13, ink);
    }
}

// Draw a small heart from two circles and a triangle.
static void DrawHeart(int x, int y, int size, Color color)
{
    DrawCircle(x - size/2, y, (float)size*0.55f, color);
    DrawCircle(x + size/2, y, (float)size*0.55f, color);
    DrawTriangle((Vector2){ x - size, y }, (Vector2){ x, y + size },
                 (Vector2){ x + size, y }, color);
}

// Keep the speech inside the compact window, even at a screen edge.
static void DrawSpeech(const char *message)
{
    const int font = 11;
    int width = MeasureText(message, font) + 14;
    int x = (PET_SIZE - width)/2;
    int lines = 1;
    for (int i = 0; message[i]; i++) {
        if (message[i] == '\n') lines++;
    }
    Rectangle bubble = { (float)x, 1, (float)width, (float)(8 + 14*lines) };
    DrawRectangleRounded(bubble, 0.35f, 6, ink);
    DrawText(message, x + 7, 5, font, pale);
}

// Use a few deterministic particles. Reduced motion displays the same cue in place.
static void DrawReaction(const Reaction *reaction, double clock, bool reduced, int affection)
{
    if (!reaction->message || clock >= reaction->end) return;
    float age = reduced ? 0.0f : (float)(clock - reaction->start);
    if (reaction->magic == MAGIC_HEARTS) {
        int count = affection >= 75 ? 7 : 4;
        Color pink = {249, 146, 187, 255};
        for (int i = 0; i < count; i++) {
            int x = i%2 == 0 ? 12 + 4*i : 115 - 3*i;
            int y = 57 + 7*i - (int)(age*10);
            DrawHeart(x, y, i < 4 ? 4 : 3, pink);
        }
    } else if (reaction->magic == MAGIC_SPARK) {
        int y = 44 - (int)(age*7);
        Color gold = {255, 218, 138, 255};
        DrawLineEx((Vector2){107, y}, (Vector2){114, y + 6}, 3, gold);
        DrawLineEx((Vector2){114, y + 6}, (Vector2){107, y + 11}, 3, gold);
        DrawLineEx((Vector2){107, y + 11}, (Vector2){116, y + 17}, 3, gold);
    } else if (reaction->magic == MAGIC_LEAVES) {
        int count = affection >= 75 ? 8 : 4;
        for (int i = 0; i < count; i++) {
            int x = i%2 == 0 ? 14 + 3*i : 115 - 2*i;
            int y = 67 + 4*i - (int)(age*11);
            DrawEllipse(x, y, 4, 2, (Color){139, 234, 137, 255});
        }
    } else if (reaction->magic == MAGIC_STAR) {
        int x = 104 + (int)(9*sinf(age*4.0f));
        DrawPoly((Vector2){(float)x, 51}, 4, 9, 45, (Color){255, 214, 119, 255});
        DrawPoly((Vector2){(float)x, 51}, 4, 7, 0, (Color){255, 214, 119, 255});
        if (affection >= 75) DrawCircle(x + 8, 38, 2, pale);
    }
    DrawSpeech(reaction->message);
}

// Sleep owns the shield, so it disappears immediately on waking.
static void DrawSleepShield(int affection)
{
    Color blue = {123, 183, 255, 255};
    DrawEllipseLines(64, 74, 60, 44, blue);
    if (affection >= 75) DrawEllipseLines(64, 74, 58, 42, blue);
    DrawText("Zzz", 99, 25, 13, blue);
}

// Choose speech and one matching visual cue for a real completed pet action.
static Reaction MakeReaction(Pet *pet, ClickHistory *history, double clock)
{
    Mood mood = ReactToClick(pet, history, clock);
    Reaction reaction = { .message = MoodMessage(mood), .face = mood,
                         .magic = MAGIC_HEARTS, .start = clock, .end = clock + 2.4 };
    printf("Reaction: %s\n", reaction.message);
    if (mood == MOOD_ANNOYED) {
        reaction.message = "A little space,\nplease!";
        reaction.magic = MAGIC_SPARK;
    } else if (mood == MOOD_LONELY) {
        reaction.message = "You forgot\nabout me...";
    } else if (mood == MOOD_SLEEPING) {
        reaction.magic = MAGIC_NONE;
    }
    return reaction;
}

// Take a new travel direction after each short rest or nap.
static void BeginWalk(Motion *motion)
{
    motion->direction = GetRandomValue(0, 1) ? 1 : -1;
    motion->walking = true;
    motion->changeAt = motion->clock + GetRandomValue(3, 5);
    puts("Activity: walk.");
}

// Move the actual window in physical pixels, keeping fractional movement between frames.
static bool AdvanceMotion(Motion *motion, Pet *pet, const PetGesture *gesture, Rectangle work,
                          Vector2 scale, double elapsed, bool blocked)
{
    Vector2 actual = GetWindowPosition();
    if ((int)motion->position.x != (int)actual.x || (int)motion->position.y != (int)actual.y) {
        motion->position = actual;
    }
    if (blocked || motion->reduced || pet->sleeping || elapsed <= 0.0 || elapsed > 5.0) return false;
    bool hovered = IsCursorOnScreen() && OverPet(GetMousePosition());
    if (hovered || gesture->pressed) return false;

    motion->clock += elapsed;
    if (motion->clock >= motion->changeAt) {
        if (motion->walking) {
            motion->walking = false;
            motion->changeAt = motion->clock + 1.5;
            puts("Activity: rest.");
        } else {
            IdleChoice choice = ChooseIdle(pet, GetRandomValue(0, 99));
            if (choice == IDLE_WALK) {
                BeginWalk(motion);
            } else {
                motion->changeAt = motion->clock + 1.5;
                if (choice == IDLE_NAP && pet->stats.energy < 100) pet->sleeping = true;
                if (choice == IDLE_FOOD) return true;
            }
        }
    }
    if (!motion->walking) return false;

    // Walk sideways, gradually returning to the ground after being moved higher up.
    float seconds = (float)elapsed;
    Vector2 target = { motion->position.x + motion->direction*65.0f*scale.x*seconds,
                       fminf(GroundY(work), motion->position.y + 100.0f*scale.y*seconds) };
    Vector2 bounded = ClampWindow(target, work);
    if (bounded.x != target.x) {
        motion->direction = -motion->direction;
        puts("Turned at a work-area edge.");
    }
    motion->position = bounded;
    if ((int)bounded.x != (int)actual.x || (int)bounded.y != (int)actual.y) {
        SetWindowPosition((int)bounded.x, (int)bounded.y);
    }
    return false;
}

// Take one snapshot for demo mode and restore it when normal play resumes.
static void ToggleDemo(Pet *pet, Pet *normal, bool *demo)
{
    if (*demo) *pet = *normal;
    else *normal = *pet;
    *demo = !*demo;
    puts(*demo ? "Demo: on." : "Demo: off.");
}

// Report checkpoint values from the C model without changing them.
static void ReportStats(const Pet *pet)
{
    printf("Needs: %d %d %d %d\n",
           pet->stats.hunger, pet->stats.happiness, pet->stats.energy, pet->stats.affection);
}

// Care is committed until its animation deadline, including under an open panel.
static bool CareInProgress(const App *app)
{
    return app->careUntil > app->clock;
}

// Use the view name in both the panel heading and the checkpoint log.
static const char *ScreenName(Screen screen)
{
    const char *names[] = { "Pet", "Menu", "Stats", "Games", "Tic-Tac-Toe",
                            "Guess the Number", "Rock-Paper-Scissors", "Memory Match", "Save problem" };
    return names[screen];
}

// These panels own a round. The selector and Stats never do.
static bool InGame(Screen screen)
{
    return screen >= VIEW_TIC && screen <= VIEW_MEMORY;
}

// Calculate physical canvas size for the current drawing scale.
static int ResizeView(const App *app)
{
    bool petView = app->screen == VIEW_PET;
    int width = (int)lroundf(petView ? PET_SIZE*app->scale.x : PANEL_WIDTH*app->panelScale);
    int height = (int)lroundf(petView ? PET_SIZE*app->scale.y : PANEL_HEIGHT*app->panelScale);
    SetWindowSize(width, height);
    return width;
}

// Recalibrate a changed display without drawing a maximized probe on the desktop.
static void RefreshDisplay(App *app, double realTime)
{
    if (realTime < app->displayCheckAt) return;
    app->displayCheckAt = realTime + 1.0;
    Vector2 scale = GetWindowScaleDPI();
    int width = GetMonitorWidth(0);
    int height = GetMonitorHeight(0);
    if (width == app->monitorWidth && height == app->monitorHeight &&
        scale.x == app->scale.x && scale.y == app->scale.y) return;

    bool hadFocus = IsWindowFocused();
    Vector2 origin = GetWindowPosition();
    SetWindowState(FLAG_WINDOW_HIDDEN);
    Rectangle measured;
    if (MeasureWorkArea(&measured)) app->work = measured;
    app->monitorWidth = width;
    app->monitorHeight = height;
    app->scale = GetWindowScaleDPI();
    app->panelScale = fminf(app->scale.x, fminf(app->work.width/PANEL_WIDTH, app->work.height/PANEL_HEIGHT));
    ResizeView(app);
    origin = ClampWindow(origin, app->work);
    SetWindowPosition((int)origin.x, (int)origin.y);
    app->gesture.pressed = app->gesture.dragging = false;
    app->pressed = -1;
    ShowOverlay();
    if (hadFocus) SetWindowFocused();
    printf("Display updated: %.0f %.0f %.0f %.0f, scale %.2f.\n",
           app->work.x, app->work.y, app->work.width, app->work.height, app->scale.x);
}

// Resize in physical pixels and remember the pet position only when leaving PET.
static void ChangeScreen(App *app, Screen screen)
{
    Screen previous = app->screen;
    if (previous == VIEW_PET) app->petOrigin = GetWindowPosition();
    app->screen = screen;
    SetWindowTitle(screen == VIEW_PET ? "Lumi" : TextFormat("Lumi | %s", ScreenName(screen)));
    app->focused = 0;
    app->pressed = -1;
    app->gesture.pressed = app->gesture.dragging = false;
    app->reaction = (Reaction){0};

    if (screen == VIEW_PET || previous == VIEW_PET) {
        int width = ResizeView(app);
        Vector2 target = app->petOrigin;
        if (screen != VIEW_PET) {
            float right = app->petOrigin.x + 96.0f*app->scale.x;
            target.x = right + width <= app->work.x + app->work.width
                       ? right : app->petOrigin.x + 32.0f*app->scale.x - width;
        }
        target = ClampWindow(target, app->work);
        SetWindowPosition((int)target.x, (int)target.y);
    }
    printf("Screen: %s\n", ScreenName(screen));
}

// Use one button list to keep visual layout, mouse hit tests and keyboard order together.
static PanelButtons BuildButtons(const App *app)
{
    PanelButtons buttons = {0};
    if (app->screen == VIEW_MENU) {
        const char *labels[] = { "Feed", "Play", "Sleep", "Show Stats", "Games", "Exit" };
        const Action actions[] = { ACTION_FEED, ACTION_PLAY, ACTION_SLEEP, ACTION_STATS, ACTION_GAMES, ACTION_EXIT };
        bool canCare = !app->paused && !CareInProgress(app);
        for (int i = 0; i < 6; i++) {
            buttons.items[i] = (PanelButton){ {22, (float)(84 + i*38), 300, 32}, labels[i], actions[i],
                                              (i < 3 && canCare) || (i == 4 && canCare) || i == 3 || i == 5 };
        }
        buttons.count = 6;
    } else if (app->screen == VIEW_GAMES) {
        const char *labels[] = { "Tic-Tac-Toe", "Guess the Number", "Rock-Paper-Scissors", "Memory Match" };
        for (int i = 0; i < 4; i++) {
            buttons.items[i] = (PanelButton){ {22, (float)(88 + i*44), 300, 36}, labels[i],
                                               (Action)(ACTION_TIC + i), true };
        }
        buttons.items[4] = (PanelButton){ {22, 318, 300, 34}, "Back", ACTION_BACK, true };
        buttons.count = 5;
    } else if (app->screen == VIEW_TIC) {
        for (int i = 0; i < TIC_CELLS; i++) {
            int cell = app->tic.cells[i];
            const char *label = cell == 1 ? "X" : (cell == -1 ? "O" : "");
            buttons.items[i] = (PanelButton){ { (float)(70 + (i%3)*69), (float)(90 + (i/3)*60), 62, 53 },
                                              label, ACTION_CELL, app->round == ROUND_ACTIVE && cell == 0 };
        }
        buttons.count = TIC_CELLS;
    } else if (app->screen == VIEW_GUESS) {
        buttons.items[0] = (PanelButton){ {22, 177, 300, 34}, "Check guess", ACTION_SUBMIT, app->round == ROUND_ACTIVE };
        buttons.count = 1;
    } else if (app->screen == VIEW_HANDS) {
        const char *labels[] = { "Rock", "Paper", "Scissors" };
        for (int i = 0; i < 3; i++) {
            buttons.items[i] = (PanelButton){ {22, (float)(91 + i*44), 300, 36}, labels[i],
                                               ACTION_HAND, app->round == ROUND_ACTIVE };
        }
        buttons.count = 3;
    } else if (app->screen == VIEW_MEMORY) {
        for (int i = 0; i < MEMORY_CARDS; i++) {
            bool hidden = !app->memory.matched[i] && app->memory.first != i && app->memory.second != i;
            bool enabled = hidden && app->round == ROUND_ACTIVE && app->memory.second < 0;
            buttons.items[i] = (PanelButton){ { (float)(54 + (i%4)*60), (float)(88 + (i/4)*45), 55, 40 },
                                              hidden ? "?" : "", ACTION_CELL, enabled };
        }
        buttons.count = MEMORY_CARDS;
    } else if (app->screen == VIEW_SAVE) {
        buttons.items[0] = (PanelButton){ {22, 225, 300, 37}, "Retry", ACTION_RETRY, app->saveError != SAVE_READ_ONLY };
        buttons.items[1] = (PanelButton){ {22, 275, 300, 37},
                                           app->saveForExit ? "Exit without saving" : "Continue unsaved",
                                           ACTION_SKIP, true };
        buttons.count = 2;
    } else {
        buttons.items[0] = (PanelButton){ {22, 318, 300, 34}, "Back", ACTION_BACK, true };
        buttons.count = 1;
    }
    if (InGame(app->screen)) {
        buttons.items[buttons.count++] = (PanelButton){ {22, 318, 142, 34}, "Back", ACTION_BACK, true };
        buttons.items[buttons.count++] = (PanelButton){ {180, 318, 142, 34}, "Replay", ACTION_REPLAY,
                                                        app->round != ROUND_ACTIVE };
    }
    return buttons;
}

// Cycle only through actions that can actually be used.
static int NextButton(const PanelButtons *buttons, int current, int step)
{
    for (int checked = 0; checked < buttons->count; checked++) {
        current = (current + step + buttons->count)%buttons->count;
        if (buttons->items[current].enabled) return current;
    }
    return 0;
}

// Arrows move within a board. Tab still reaches the controls below it.
static void MoveBoardFocus(App *app, const PanelButtons *buttons, int step, int cells)
{
    int next = app->focused;
    if (next >= cells) {
        next = 0;
        if (buttons->items[next].enabled) app->focused = next;
    }
    for (int i = 0; i < cells; i++) {
        next = (next + step + cells)%cells;
        if (buttons->items[next].enabled) {
            app->focused = next;
            return;
        }
    }
}

// Activate a button only on Enter or on a matching mouse press and release.
static Action ReadPanelAction(App *app, const PanelButtons *buttons)
{
    if (!IsWindowFocused()) {
        app->pressed = -1;
        return ACTION_NONE;
    }
    if (IsKeyPressed(KEY_ESCAPE)) return ACTION_BACK;
    if (!buttons->items[app->focused].enabled) app->focused = NextButton(buttons, app->focused, 1);

    bool backward = IsKeyDown(KEY_LEFT_SHIFT) || IsKeyDown(KEY_RIGHT_SHIFT);
    if (IsKeyPressed(KEY_TAB)) app->focused = NextButton(buttons, app->focused, backward ? -1 : 1);
    if ((app->screen == VIEW_TIC || app->screen == VIEW_MEMORY) && app->round == ROUND_ACTIVE) {
        int cells = app->screen == VIEW_TIC ? TIC_CELLS : MEMORY_CARDS;
        int columns = app->screen == VIEW_TIC ? 3 : 4;
        if (IsKeyPressed(KEY_LEFT)) MoveBoardFocus(app, buttons, -1, cells);
        if (IsKeyPressed(KEY_RIGHT)) MoveBoardFocus(app, buttons, 1, cells);
        if (IsKeyPressed(KEY_UP)) MoveBoardFocus(app, buttons, -columns, cells);
        if (IsKeyPressed(KEY_DOWN)) MoveBoardFocus(app, buttons, columns, cells);
    } else {
        if (IsKeyPressed(KEY_DOWN)) app->focused = NextButton(buttons, app->focused, 1);
        if (IsKeyPressed(KEY_UP)) app->focused = NextButton(buttons, app->focused, -1);
    }
    if (IsKeyPressed(KEY_ENTER) || IsKeyPressed(KEY_KP_ENTER)) {
        app->pressed = -1;
        return buttons->items[app->focused].action;
    }

    Vector2 mouse = GetMousePosition();
    mouse = (Vector2){ mouse.x*app->scale.x/app->panelScale, mouse.y*app->scale.y/app->panelScale };
    int hovered = -1;
    for (int i = 0; i < buttons->count; i++) {
        if (buttons->items[i].enabled && CheckCollisionPointRec(mouse, buttons->items[i].bounds)) hovered = i;
    }
    if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) {
        app->pressed = hovered;
        if (hovered >= 0) app->focused = hovered;
    }
    if (IsMouseButtonReleased(MOUSE_BUTTON_LEFT)) {
        bool activate = hovered >= 0 && hovered == app->pressed;
        app->pressed = -1;
        if (activate) return buttons->items[hovered].action;
    }
    return ACTION_NONE;
}

// Present a result once, with a brief victory effect over the panel.
static void DrawResult(const App *app, int y)
{
    const char *messages[] = { "You won!", "Lumi won", "Draw", "Round ended" };
    if (app->round < ROUND_WIN || app->round > ROUND_QUIT) return;
    DrawText(messages[app->round - ROUND_WIN], 22, y, 18, mint);
    double age = app->clock - app->resultTime;
    if (app->round == ROUND_WIN && age <= 0.9) {
        int count = app->pet.stats.affection >= 75 ? 12 : 7;
        float reach = app->motion.reduced ? 21.0f : 10.0f + 20.0f*(float)age;
        for (int i = 0; i < count; i++) {
            float angle = i*2.0f*PI/count;
            DrawPoly((Vector2){290 + cosf(angle)*reach, y + 8 + sinf(angle)*reach},
                     4, 3, 0, (Color){255, 214, 119, 255});
        }
    }
}

// Each Memory pair is distinguished by shape as well as color.
static void DrawCardSymbol(int symbol, int x, int y)
{
    Color gold = {255, 219, 126, 255};
    Color pink = {249, 146, 187, 255};
    Vector2 center = { (float)x, (float)y };
    switch (symbol) {
        case 0: DrawCrescent(x, y, 9, 1, mint); break;
        case 1: DrawHeart(x, y - 2, 7, pink); break;
        case 2: DrawPoly(center, 4, 11, 0, gold); break;
        case 3: DrawPoly(center, 3, 12, -90, lavender); break;
        case 4: DrawCircle(x, y, 9, mint); DrawCircle(x, y, 4, ink); break;
        case 5: DrawRectangle(x - 9, y - 8, 18, 16, pink); break;
        case 6: DrawPoly(center, 6, 10, 0, gold); break;
        default: DrawEllipse(x, y, 12, 6, pale); break;
    }
}

// Show the active game's instructions, feedback and end condition.
static void DrawGameDetails(const App *app)
{
    if (app->screen == VIEW_TIC && app->round == ROUND_ACTIVE) {
        DrawText("You are X. Make a line of three.", 22, 285, 14, pale);
    } else if (app->screen == VIEW_GUESS) {
        DrawText("Guess from 1 to 100. You have seven tries.", 22, 90, 13, pale);
        DrawText(TextFormat("Attempts: %d / 7", app->guess.attempts), 22, 112, 13, mint);
        DrawRectangleRounded((Rectangle){22, 134, 300, 34}, 0.25f, 6, (Color){67, 55, 93, 255});
        DrawText(app->guessLength ? app->guessInput : "Type a number", 34, 142, 15, pale);
        if (app->guessInvalid) {
            DrawText("Enter a whole number from 1 to 100.", 22, 228, 13, pale);
        } else if (app->round == ROUND_ACTIVE && app->guess.attempts > 0) {
            const char *direction = app->guess.lastGuess < app->guess.secret ? "Higher" : "Lower";
            DrawText(TextFormat("%s. %s!", direction, GuessTemperature(&app->guess)), 22, 228, 17, mint);
        } else if (app->round == ROUND_LOSS) {
            DrawText(TextFormat("The number was %d.", app->guess.secret), 22, 228, 14, pale);
        }
    } else if (app->screen == VIEW_HANDS) {
        if (app->round == ROUND_ACTIVE) {
            DrawText("Choose a hand to play one round.", 22, 244, 14, pale);
        } else {
            const char *hands[] = { "Rock", "Paper", "Scissors" };
            DrawText(TextFormat("You: %s    Lumi: %s", hands[app->playerHand], hands[app->petHand]),
                     22, 241, 15, pale);
        }
    } else if (app->screen == VIEW_MEMORY && app->round == ROUND_ACTIVE) {
        DrawText(TextFormat("Find pairs   %d / 8    Turns %d / 20", app->memory.pairs, app->memory.turns),
                 22, 279, 14, pale);
    }
    DrawResult(app, 282);
}

// Draw the selection marker and readable labels on the opaque panel.
static void DrawPanel(const App *app)
{
    BeginMode2D((Camera2D){ .zoom = app->panelScale });
    DrawRectangleRounded((Rectangle){0, 0, PANEL_WIDTH, PANEL_HEIGHT}, 0.10f, 10, ink);
    const char *title = app->screen == VIEW_MENU ? "Lumi" : ScreenName(app->screen);
    DrawText(title, 22, 21, app->screen == VIEW_HANDS ? 22 : 25, pale);
    DrawCrescent(306, 34, 15, 1, mint);
    const char *mode = "Desktop companion";
    if (app->screen == VIEW_SAVE) mode = "Lumi is paused here";
    else if (app->saveReadOnly) mode = "Read-only save";
    else if (app->paused) mode = "Paused";
    else if (CareInProgress(app)) mode = "Care in progress";
    else if (app->demo) mode = "Demo speed";
    else if (app->pet.sleeping) mode = "Lumi is asleep";
    DrawText(mode, 23, 56, 13, mint);
    if (app->screen == VIEW_STATS) {
        const char *labels[] = { "Hunger", "Happiness", "Energy", "Affection" };
        Stats stats = app->pet.stats;
        int values[] = { stats.hunger, stats.happiness, stats.energy, stats.affection };
        for (int i = 0; i < 4; i++) {
            int y = 89 + i*47;
            DrawText(labels[i], 22, y, 15, pale);
            DrawText(TextFormat("%d / 100", values[i]), 243, y, 15, pale);
            DrawRectangle(22, y + 21, 300, 5, violet);
            DrawRectangle(22, y + 21, values[i]*3, 5, mint);
        }
        DrawText("Higher hunger means Lumi needs food.", 22, 285, 12, pale);
    } else if (app->screen == VIEW_MENU) {
        DrawText("M Menu   Space Pet   P Pause", 22, 325, 12, pale);
        DrawText(app->motion.reduced ? "R Motion off   D Demo   Esc Close"
                   : "R Reduced motion   D Demo   Esc Close", 22, 345, 12, pale);
    } else if (InGame(app->screen)) {
        DrawGameDetails(app);
    } else if (app->screen == VIEW_SAVE) {
        const char *message = "Lumi could not write this save.";
        if (app->saveError == SAVE_CONFLICT) message = "Another writer changed this save.";
        if (app->saveError == SAVE_READ_ONLY) message = "This save slot is read-only.";
        DrawText(message, 22, 106, 15, pale);
        if (app->saveError != SAVE_READ_ONLY) DrawText("Retry uses the same stats.", 22, 139, 13, mint);
        DrawText(app->saveForExit ? "Choose how to close Lumi." : "Choose how to continue.", 22, 168, 13, pale);
    }
    PanelButtons buttons = BuildButtons(app);
    for (int i = 0; i < buttons.count; i++) {
        PanelButton button = buttons.items[i];
        bool focus = button.enabled && i == app->focused;
        DrawRectangleRounded(button.bounds, 0.25f, 6, focus ? mint : (Color){67, 55, 93, 255});
        int font = button.action == ACTION_CELL ? 24 : 15;
        int textX = (int)button.bounds.x + 11;
        if (button.action == ACTION_CELL) textX = (int)(button.bounds.x + (button.bounds.width - MeasureText(button.label, font))/2);
        int textY = (int)(button.bounds.y + (button.bounds.height - font)/2);
        DrawText(button.label, textX, textY, font,
                 focus ? ink : (button.enabled ? pale : (Color){184, 173, 205, 255}));
        if (app->screen == VIEW_MEMORY && i < MEMORY_CARDS &&
            (app->memory.matched[i] || app->memory.first == i || app->memory.second == i)) {
            DrawCardSymbol(app->memory.symbols[i], (int)(button.bounds.x + button.bounds.width/2),
                           (int)(button.bounds.y + button.bounds.height/2));
        }
    }
    EndMode2D();
}

// Apply a single menu action and return with its reward or refusal message.
static void HandleCare(App *app, Action action)
{
    if (app->paused || CareInProgress(app)) return;
    CareAction care = (CareAction)(action - ACTION_FEED);
    CareResult result = ApplyCare(&app->pet, care);
    const char *messages[] = { "", "Already full", "Too tired", "Already asleep", "Fully rested" };
    const char *message = messages[result];
    Magic magic = MAGIC_NONE;
    double duration = 1.8;
    if (result == CARE_ACCEPTED) {
        app->motion.walking = false;
        app->care = care;
        if (care == CARE_FEED) {
            message = "Munch...";
            magic = MAGIC_LEAVES;
            duration = 2.5;
            app->careUntil = app->clock + duration;
        } else if (care == CARE_PLAY) {
            message = "Catch the star!";
            magic = MAGIC_STAR;
            app->careUntil = app->clock + duration;
        } else {
            message = "Good night";
            app->history.count = 0;
        }
    }
    ChangeScreen(app, VIEW_PET);
    app->reaction = (Reaction){ message, ChooseMood(&app->pet), magic, app->clock, app->clock + duration };
    printf("Care: %s\n", message);
    ReportStats(&app->pet);
}

// Report only the first outcome of a round, including quit on system close.
static void CompleteRound(App *app, RoundResult result)
{
    if (FinishRound(&app->pet, &app->round, result)) {
        const char *labels[] = { "Win", "Loss", "Draw", "Quit" };
        app->resultTime = app->clock;
        if (InGame(app->screen) && result != ROUND_QUIT) {
            app->focused = BuildButtons(app).count - 1;
        }
        printf("Round: %s\n", labels[result - ROUND_WIN]);
        ReportStats(&app->pet);
    }
}

// Replay and the selector reset only the game being opened.
static void OpenGame(App *app, Screen screen)
{
    if (screen == VIEW_TIC) {
        ResetTicTacToe(&app->tic);
    } else if (screen == VIEW_GUESS) {
        ResetGuess(&app->guess, GetRandomValue(1, 100));
        app->guessInput[0] = '\0';
        app->guessLength = 0;
        app->extraGuessChars = 0;
        app->guessInvalid = false;
    } else if (screen == VIEW_MEMORY) {
        ResetMemory(&app->memory);
        for (int i = MEMORY_CARDS - 1; i > 0; i--) {
            int j = GetRandomValue(0, i);
            int symbol = app->memory.symbols[i];
            app->memory.symbols[i] = app->memory.symbols[j];
            app->memory.symbols[j] = symbol;
        }
        app->memoryFocus = 0;
    }
    StartRound(&app->round);
    ChangeScreen(app, screen);
}

// Reject a filled square before the companion is allowed to move.
static void ChooseTicCell(App *app, int cell)
{
    if (app->round != ROUND_ACTIVE) return;
    RoundResult result = PlayTicTacToe(&app->tic, cell, 1);
    if (result == ROUND_NONE) return;
    RecordInteraction(&app->pet);
    printf("X: %d\n", cell);
    if (result == ROUND_ACTIVE) {
        int empty = CountEmptySquares(&app->tic);
        int chosen = FindEmptySquare(&app->tic, GetRandomValue(0, empty - 1));
        result = PlayTicTacToe(&app->tic, chosen, -1);
        printf("O: %d\n", chosen);
    }
    if (result != ROUND_ACTIVE) CompleteRound(app, result);
}

// Retain an overflow count so a long pasted value never becomes a valid short guess.
static void ReadGuessKeys(App *app)
{
    if (app->round != ROUND_ACTIVE || !IsWindowFocused()) return;
    if (IsKeyPressed(KEY_BACKSPACE)) {
        if (app->extraGuessChars > 0) app->extraGuessChars--;
        else if (app->guessLength > 0) app->guessInput[--app->guessLength] = '\0';
        app->guessInvalid = false;
    }
    for (int key = GetCharPressed(); key != 0; key = GetCharPressed()) {
        if (key < 32) continue;
        if (app->guessLength >= GUESS_INPUT_SIZE - 1) {
            if (app->extraGuessChars < 10000) app->extraGuessChars++;
        } else {
            app->guessInput[app->guessLength++] = key <= 126 ? (char)key : '?';
            app->guessInput[app->guessLength] = '\0';
        }
        app->guessInvalid = false;
        app->focused = 0;
    }
}

// Spend an attempt and reset the entry only after a valid submission.
static void CheckGuess(App *app)
{
    if (app->round != ROUND_ACTIVE) return;
    RoundResult result = app->extraGuessChars > 0 ? ROUND_NONE : SubmitGuess(&app->guess, app->guessInput);
    app->guessInvalid = result == ROUND_NONE;
    if (app->guessInvalid) {
        puts("Guess: invalid.");
        return;
    }
    app->guessInput[0] = '\0';
    app->guessLength = 0;
    RecordInteraction(&app->pet);
    printf("Guess: attempt %d.\n", app->guess.attempts);
    if (result != ROUND_ACTIVE) CompleteRound(app, result);
}

// Sample the opponent once. Finished rounds ignore further choice input.
static void ChooseHand(App *app, int choice)
{
    if (app->round != ROUND_ACTIVE) return;
    app->playerHand = (Hand)choice;
    app->petHand = (Hand)GetRandomValue(ROCK, SCISSORS);
    RecordInteraction(&app->pet);
    printf("Hands: %d %d.\n", app->playerHand, app->petHand);
    CompleteRound(app, CompareHands(app->playerHand, app->petHand));
}

// Ignore occupied cards and wait for mismatch feedback before accepting another pick.
static void ChooseMemoryCard(App *app, int card)
{
    if (app->round != ROUND_ACTIVE) return;
    RoundResult result = PickCard(&app->memory, card, app->clock);
    if (result == ROUND_NONE) return;
    RecordInteraction(&app->pet);
    app->memoryFocus = card;
    printf("Memory: card %d, turns %d.\n", card, app->memory.turns);
    if (result != ROUND_ACTIVE) CompleteRound(app, result);
}

// Use a stable per-user directory regardless of where the executable is started.
static void InitializeSave(App *app)
{
    const char *local = getenv("LOCALAPPDATA");
    if (local && local[0] && IsPathAbsolute(local)) {
        int length = snprintf(app->saveDirectory, sizeof(app->saveDirectory), "%s/Lumi", local);
        if (length < 0 || (size_t)length >= sizeof(app->saveDirectory)) app->saveDirectory[0] = '\0';
    }
    LoadResult result = LoadSave(&app->save, app->saveDirectory, &app->pet.stats);
    const char *message = NULL;
    if (result == LOAD_BACKUP) message = "Recovered\nbackup";
    if (result == LOAD_DAMAGED) message = "Save damaged\nUsing defaults";
    if (result == LOAD_READ_ONLY) {
        app->saveReadOnly = true;
        message = "Read-only save";
    }
    if (message) app->reaction = (Reaction){ message, ChooseMood(&app->pet), MAGIC_NONE, 0, 3.5 };
    const char *status[] = { "defaults", "primary", "backup", "damaged", "read-only" };
    printf("Load: %s.\n", status[result]);
}

// Resolve a save once, or keep its exact snapshot on the warning screen.
static void TrySave(App *app, double realTime)
{
    SaveResult result = SAVE_ERROR;
    if (app->saveReadOnly) {
        result = SAVE_READ_ONLY;
    } else {
        if (!DirectoryExists(app->saveDirectory)) MakeDirectory(app->saveDirectory);
        if (DirectoryExists(app->saveDirectory)) result = SaveSnapshot(&app->save, app->snapshot);
    }
    if (result == SAVE_OK) {
        printf("Saved: %s.\n", app->saveForExit ? "exit" : "autosave");
        app->lastSave = realTime;
        if (app->saveForExit) app->done = true;
        else if (app->screen == VIEW_SAVE) ChangeScreen(app, app->resume);
        return;
    }
    app->saveError = result;
    printf("Save failed: %s.\n", app->saveForExit ? "exit" : "autosave");
    if (app->screen != VIEW_SAVE) {
        app->resume = app->screen;
        ChangeScreen(app, VIEW_SAVE);
    }
}

// Apply a quit result at most once, then take the post-quit snapshot for saving.
static void RequestSave(App *app, bool exiting, double realTime)
{
    if (exiting && app->screen == VIEW_SAVE && app->saveForExit) return;
    if (exiting) CompleteRound(app, ROUND_QUIT);
    app->saveForExit = exiting;
    app->snapshot = app->demo ? app->normal.stats : app->pet.stats;
    TrySave(app, realTime);
}

// A warning consumes only explicit Retry or Skip and keeps simulation frozen.
static void UpdateSaveWarning(App *app, double realTime)
{
    PanelButtons buttons = BuildButtons(app);
    Action action = ReadPanelAction(app, &buttons);
    if (action == ACTION_RETRY) {
        TrySave(app, realTime);
    } else if (action == ACTION_SKIP) {
        puts("Save skipped.");
        app->lastSave = realTime;
        if (app->saveForExit) app->done = true;
        else ChangeScreen(app, app->resume);
    }
}

// Handle only the screen present at frame start, so an opening click is consumed.
static void UpdateView(App *app, double elapsed)
{
    if (app->screen != VIEW_PET) {
        if (app->screen == VIEW_GUESS) ReadGuessKeys(app);
        PanelButtons buttons = BuildButtons(app);
        Action action = ReadPanelAction(app, &buttons);
        if (action >= ACTION_FEED && action <= ACTION_SLEEP) {
            HandleCare(app, action);
        } else if (action == ACTION_STATS) {
            if (!app->paused) RecordInteraction(&app->pet);
            ChangeScreen(app, VIEW_STATS);
            ReportStats(&app->pet);
        } else if (action == ACTION_GAMES) {
            ChangeScreen(app, VIEW_GAMES);
        } else if (action >= ACTION_TIC && action <= ACTION_MEMORY) {
            OpenGame(app, (Screen)(VIEW_TIC + action - ACTION_TIC));
        } else if (action == ACTION_REPLAY) {
            OpenGame(app, app->screen);
        } else if (action == ACTION_CELL) {
            if (app->screen == VIEW_TIC) ChooseTicCell(app, app->focused);
            else ChooseMemoryCard(app, app->focused);
        } else if (action == ACTION_SUBMIT) {
            CheckGuess(app);
        } else if (action == ACTION_HAND) {
            ChooseHand(app, app->focused);
        } else if (action == ACTION_BACK) {
            if (InGame(app->screen)) {
                CompleteRound(app, ROUND_QUIT);
                ChangeScreen(app, VIEW_GAMES);
            } else if (app->screen == VIEW_GAMES || app->screen == VIEW_STATS) {
                ChangeScreen(app, VIEW_MENU);
            } else {
                ChangeScreen(app, VIEW_PET);
            }
        } else if (action == ACTION_EXIT) {
            app->close = true;
        }
        if (action == ACTION_NONE && app->screen == VIEW_MEMORY &&
            app->round == ROUND_ACTIVE && app->memory.second >= 0) {
            RoundResult result = UpdateMemory(&app->memory, app->clock);
            if (result == ROUND_LOSS) CompleteRound(app, result);
            else if (app->memory.second < 0) app->focused = app->memoryFocus;
        }
        return;
    }
    bool focused = IsWindowFocused();
    if (focused && IsKeyPressed(KEY_ESCAPE)) {
        app->close = true;
        return;
    }
    if ((focused && IsKeyPressed(KEY_M)) ||
        (IsMouseButtonPressed(MOUSE_BUTTON_RIGHT) && OverPet(GetMousePosition()))) {
        if (!app->paused) RecordInteraction(&app->pet);
        ChangeScreen(app, VIEW_MENU);
        return;
    }

    bool petted = UpdateGesture(&app->gesture, app->work, app->scale);
    bool usedKey = true;
    if (focused && IsKeyPressed(KEY_P)) {
        app->paused = !app->paused;
        app->gesture.pressed = app->gesture.dragging = false;
        puts(app->paused ? "Pause: on." : "Pause: off.");
        ReportStats(&app->pet);
    } else if (focused && !app->gesture.pressed && !CareInProgress(app) && IsKeyPressed(KEY_D)) {
        if (!app->demo) {
            app->normalLastAffection = app->history.lastAffection;
            app->demoStarted = app->clock;
        }
        ToggleDemo(&app->pet, &app->normal, &app->demo);
        if (!app->demo) app->history.lastAffection = app->normalLastAffection + app->clock - app->demoStarted;
        app->reaction = (Reaction){0};
        app->history.count = 0;
        ReportStats(&app->pet);
    } else if (focused && IsKeyPressed(KEY_R)) {
        app->motion.reduced = !app->motion.reduced;
        puts(app->motion.reduced ? "Reduced motion: on." : "Reduced motion: off.");
    } else {
        usedKey = false;
    }
    if (!app->paused && !CareInProgress(app) && app->pet.stats.energy == 0 && !app->pet.sleeping) {
        app->pet.sleeping = true;
        app->motion.walking = false;
    }
    if (app->pet.sleeping) app->history.count = 0;
    if (!usedKey && !app->paused && !CareInProgress(app) && (petted || (focused && IsKeyPressed(KEY_SPACE)))) {
        app->reaction = MakeReaction(&app->pet, &app->history, app->clock);
    }
    if (app->reaction.message && app->clock >= app->reaction.end) {
        app->reaction = (Reaction){0};
        puts("Reaction cleared.");
    }
    if (AdvanceMotion(&app->motion, &app->pet, &app->gesture, app->work, app->scale, elapsed,
                      app->paused || CareInProgress(app) || app->reaction.message)) {
        app->reaction = (Reaction){ "Snack time?", ChooseMood(&app->pet),
                                    MAGIC_NONE, app->clock, app->clock + 2.4 };
    }
}

// Open a small desktop overlay without taking focus from another application.
int main(void)
{
    // Show activity as it happens, including when stdout is being captured.
    setvbuf(stdout, NULL, _IONBF, 0);
    puts("Lumi starting. Needs are listed as hunger, happiness, energy, affection.");

    SetConfigFlags(FLAG_WINDOW_TRANSPARENT | FLAG_WINDOW_UNDECORATED |
                   FLAG_WINDOW_TOPMOST | FLAG_WINDOW_UNFOCUSED | FLAG_WINDOW_HIGHDPI |
                   FLAG_WINDOW_HIDDEN);
    InitWindow(PET_SIZE, PET_SIZE, "Lumi");
    if (!IsWindowReady()) {
        fputs("Window initialization failed.\n", stderr);
        return 1;
    }
    Rectangle work;
    if (!MeasureWorkArea(&work)) {
        fputs("Could not measure the primary Windows work area.\n", stderr);
        CloseWindow();
        return 1;
    }

    // Limit CPU usage and report the display configuration for later tests.
    SetTargetFPS(60);
    Vector2 scale = GetWindowScaleDPI();
    SetWindowSize((int)lroundf(PET_SIZE*scale.x), (int)lroundf(PET_SIZE*scale.y));
    Vector2 start = { work.x + (work.width - GetRenderWidth())/2, GroundY(work) };
    Vector2 bounded = ClampWindow(start, work);
    SetWindowPosition((int)bounded.x, (int)bounded.y);
    ShowOverlay();
    printf("raylib %s, display %d x %d, window scale %.2f x %.2f\n",
           RAYLIB_VERSION, GetMonitorWidth(0), GetMonitorHeight(0), scale.x, scale.y);
    printf("Work area: %.0f %.0f %.0f %.0f; client: %d %d\n",
           work.x, work.y, work.width, work.height, GetRenderWidth(), GetRenderHeight());

    // Esc has screen-specific behavior. WindowShouldClose still handles Alt+F4.
    SetExitKey(KEY_NULL);
    int frames = 0;
    App app = { .work = work, .scale = scale, .pressed = -1,
                .monitorWidth = GetMonitorWidth(0), .monitorHeight = GetMonitorHeight(0),
                .motion = { .position = bounded, .changeAt = 1.0, .direction = 1 } };
    app.panelScale = fminf(scale.x, fminf(work.width/PANEL_WIDTH, work.height/PANEL_HEIGHT));
    InitPet(&app.pet);
    InitClickHistory(&app.history);
    InitializeSave(&app);
    app.lastSave = GetTime();
    double previous = GetTime();
    ReportStats(&app.pet);
    while (!app.done) {
        double now = GetTime();
        double elapsed = now - previous;
        previous = now;
        if (WindowShouldClose()) {
            RequestSave(&app, true, now);
        } else if (app.screen == VIEW_SAVE) {
            UpdateSaveWarning(&app, now);
        } else {
            Stats before = app.pet.stats;
            AdvanceNeeds(&app.pet, elapsed, app.paused, app.demo);
            if (!app.paused && elapsed <= 5.0) app.clock += elapsed;
            UpdateView(&app, elapsed);
            Stats after = app.pet.stats;
            if (before.hunger != after.hunger || before.happiness != after.happiness ||
                before.energy != after.energy || before.affection != after.affection) ReportStats(&app.pet);
            if (app.close) {
                app.close = false;
                RequestSave(&app, true, now);
            } else if (!app.saveReadOnly && now - app.lastSave >= 300.0) {
                RequestSave(&app, false, now);
            }
        }
        if (app.done) break;
        RefreshDisplay(&app, now);
        BeginDrawing();
        ClearBackground(BLANK);
        if (app.screen == VIEW_PET) {
            bool blink = !app.motion.reduced && fmod(app.clock, 3.4) >= 3.25;
            bool moving = app.motion.walking && !app.pet.sleeping && !app.motion.reduced &&
                          !app.gesture.pressed && !app.reaction.message &&
                          !(IsCursorOnScreen() && OverPet(GetMousePosition()));
            int stride = moving ? (int)lround(sin(app.motion.clock*13.0)*5.0) : 0;
            bool chew = CareInProgress(&app) && app.care == CARE_FEED && !app.motion.reduced &&
                        fmod(app.clock, 0.4) > 0.2;
            if (CareInProgress(&app) && app.care == CARE_PLAY && !app.motion.reduced) {
                stride = (int)lround(sin(app.clock*15.0)*5.0);
            }
            Mood face = app.reaction.message ? app.reaction.face : ChooseMood(&app.pet);
            DrawFox(app.motion.direction, app.pet.sleeping, blink, stride, face, chew);
            if (app.pet.sleeping) DrawSleepShield(app.pet.stats.affection);
            DrawReaction(&app.reaction, app.clock, app.motion.reduced, app.pet.stats.affection);
            if (app.paused || app.demo) {
                const char *badge = app.paused ? (app.demo ? "PAUSED  DEMO" : "PAUSED") : "DEMO";
                DrawRectangleRounded((Rectangle){3, 113, (float)MeasureText(badge, 9) + 10, 13},
                                     0.35f, 6, ink);
                DrawText(badge, 8, 115, 9, pale);
            }
        } else {
            DrawPanel(&app);
        }
        EndDrawing();
        frames++;
    }

    // Release graphics resources once after leaving the loop.
    CloseWindow();
    printf("Closed after %d frames.\n", frames);
    return frames > 0 ? 0 : 1;
}
