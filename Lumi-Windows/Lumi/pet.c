#include "pet.h"
#include <errno.h>
#include <share.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Keep all needs within the same bounds, even when several ticks are due.
int ClampStat(int value)
{
    if (value < 0) return 0;
    if (value > 100) return 100;
    return value;
}

// Set the first-run values and clear every partial timer interval.
void InitPet(Pet *pet)
{
    *pet = (Pet){ .stats = {20, 75, 80, 50} };
}

// Deliberate interaction restarts the neglect clock.
void RecordInteraction(Pet *pet)
{
    pet->neglectSeconds = 0.0;
}

// Waking discards partial sleep recovery and keeps the other clocks.
void WakePet(Pet *pet)
{
    pet->sleeping = false;
    pet->sleepSeconds = 0.0;
}

// Convert elapsed seconds into whole ticks and carry the fractional remainder.
static int TakeTicks(double *seconds, double elapsed, double interval)
{
    *seconds += elapsed;
    // A tiny tolerance covers rounding when a sum lands exactly on a tick.
    int ticks = (int)((*seconds + 1e-7)/interval);
    *seconds -= ticks*interval;
    if (*seconds < 0.0) *seconds = 0.0;
    return ticks;
}

// Advance the clocks owned by the activity that was active this frame.
void AdvanceNeeds(Pet *pet, double frameSeconds, bool paused, bool demo)
{
    // Discard long gaps such as system suspend and ignore paused frames.
    if (paused || frameSeconds <= 0.0 || frameSeconds > 5.0) return;
    double elapsed = demo ? frameSeconds*60.0 : frameSeconds;

    pet->stats.hunger = ClampStat(pet->stats.hunger +
                                 TakeTicks(&pet->hungerSeconds, elapsed, 180.0));
    pet->stats.affection = ClampStat(pet->stats.affection -
                                    TakeTicks(&pet->neglectSeconds, elapsed, 1800.0));
    if (pet->sleeping) {
        pet->stats.energy = ClampStat(pet->stats.energy +
                                      5*TakeTicks(&pet->sleepSeconds, elapsed, 60.0));
        if (pet->stats.energy == 100) WakePet(pet);
    } else {
        pet->stats.happiness = ClampStat(pet->stats.happiness -
                                         TakeTicks(&pet->happinessSeconds, elapsed, 300.0));
        pet->stats.energy = ClampStat(pet->stats.energy -
                                      TakeTicks(&pet->energySeconds, elapsed, 120.0));
    }
}

// Make the first awake gentle click eligible for the affection reward.
void InitClickHistory(ClickHistory *history)
{
    *history = (ClickHistory){ .lastAffection = -10.0 };
}

// Check needs in priority order to select the face and its short message.
Mood ChooseMood(const Pet *pet)
{
    if (pet->sleeping) return MOOD_SLEEPING;
    if (pet->stats.hunger >= 70) return MOOD_HUNGRY;
    if (pet->stats.energy <= 20) return MOOD_TIRED;
    if (pet->stats.affection < 30 || pet->stats.happiness < 30) return MOOD_LONELY;
    if (pet->stats.affection >= 75 && pet->stats.happiness >= 60) return MOOD_AFFECTIONATE;
    return MOOD_COMFORTABLE;
}

// Only completed pet gestures enter the short click history.
Mood ReactToClick(Pet *pet, ClickHistory *history, double now)
{
    RecordInteraction(pet);
    if (pet->sleeping) {
        history->count = 0;
        return MOOD_SLEEPING;
    }
    if (history->count == 4) {
        for (int i = 0; i < 3; i++) history->times[i] = history->times[i + 1];
        history->count--;
    }
    history->times[history->count++] = now;
    if (history->count == 4 && now - history->times[0] <= 3.0) return MOOD_ANNOYED;

    // Select the response from the current needs before rewarding the click.
    Mood mood = ChooseMood(pet);
    if (now - history->lastAffection >= 10.0) {
        pet->stats.affection = ClampStat(pet->stats.affection + 1);
        history->lastAffection = now;
    }
    return mood;
}

// Match a face to the same short message every time.
const char *MoodMessage(Mood mood)
{
    switch (mood) {
        case MOOD_SLEEPING: return "Zzz...";
        case MOOD_ANNOYED: return "A little space, please!";
        case MOOD_HUNGRY: return "Snack time?";
        case MOOD_TIRED: return "Can I nap?";
        case MOOD_LONELY: return "You forgot about me...";
        case MOOD_AFFECTIONATE: return "I missed you!";
        default: return "Hi there!";
    }
}

// Map one random sample from 0 to 99 into need-weighted idle choices.
IdleChoice ChooseIdle(const Pet *pet, int sample)
{
    int napWeight = (100 - pet->stats.energy)/3;
    int foodWeight = pet->stats.hunger/3;
    if (sample < napWeight) return IDLE_NAP;
    if (sample < napWeight + foodWeight) return IDLE_FOOD;
    if (sample < napWeight + foodWeight + 26) return IDLE_WALK;
    return IDLE_REST;
}

// Resolve one care choice. A refusal keeps needs and the previous activity.
CareResult ApplyCare(Pet *pet, CareAction action)
{
    if (action == CARE_FEED) {
        if (pet->stats.hunger == 0) return CARE_ALREADY_FULL;
        pet->stats.hunger = ClampStat(pet->stats.hunger - 25);
        pet->stats.affection = ClampStat(pet->stats.affection + 2);
        WakePet(pet);
    } else if (action == CARE_PLAY) {
        if (pet->stats.energy <= 20) return CARE_TOO_TIRED;
        pet->stats.happiness = ClampStat(pet->stats.happiness + 15);
        pet->stats.affection = ClampStat(pet->stats.affection + 3);
        pet->stats.energy = ClampStat(pet->stats.energy - 10);
        WakePet(pet);
    } else {
        if (pet->sleeping) return CARE_ALREADY_ASLEEP;
        if (pet->stats.energy == 100) return CARE_FULLY_RESTED;
        pet->sleeping = true;
    }
    RecordInteraction(pet);
    return CARE_ACCEPTED;
}

// Open one fresh round. Merely entering the selector never calls this.
void StartRound(RoundResult *round)
{
    *round = ROUND_ACTIVE;
}

// Save the result before awarding happiness so exit, Back or replay cannot repeat it.
bool FinishRound(Pet *pet, RoundResult *round, RoundResult outcome)
{
    if (*round != ROUND_ACTIVE || outcome < ROUND_WIN || outcome > ROUND_QUIT) return false;
    const int happinessDelta[] = {10, -3, 0, -2};
    *round = outcome;
    pet->stats.happiness = ClampStat(pet->stats.happiness + happinessDelta[outcome - ROUND_WIN]);
    return true;
}

// Start with nine empty cells.
void ResetTicTacToe(TicTacToe *game)
{
    *game = (TicTacToe){0};
}

// Get the range for a uniform random choice among legal pet moves.
int CountEmptySquares(const TicTacToe *game)
{
    int count = 0;
    for (int cell = 0; cell < TIC_CELLS; cell++) {
        if (game->cells[cell] == 0) count++;
    }
    return count;
}

// Find an empty cell by its zero-based rank among the empty cells.
int FindEmptySquare(const TicTacToe *game, int choice)
{
    if (choice < 0) return -1;
    for (int cell = 0; cell < TIC_CELLS; cell++) {
        if (game->cells[cell] == 0 && choice-- == 0) return cell;
    }
    return -1;
}

// Put X (1) or O (-1) in an empty cell and check for a win before a draw.
RoundResult PlayTicTacToe(TicTacToe *game, int cell, int mark)
{
    const int lines[8][3] = {
        {0, 1, 2}, {3, 4, 5}, {6, 7, 8},
        {0, 3, 6}, {1, 4, 7}, {2, 5, 8},
        {0, 4, 8}, {2, 4, 6}
    };
    if (cell < 0 || cell >= TIC_CELLS || game->cells[cell] != 0 ||
        (mark != 1 && mark != -1)) return ROUND_NONE;
    game->cells[cell] = mark;
    for (int line = 0; line < 8; line++) {
        int sum = game->cells[lines[line][0]] + game->cells[lines[line][1]] +
                  game->cells[lines[line][2]];
        if (sum == 3) return ROUND_WIN;
        if (sum == -3) return ROUND_LOSS;
    }
    if (CountEmptySquares(game) == 0) return ROUND_DRAW;
    return ROUND_ACTIVE;
}

// Choose a fresh secret and clear the attempts and previous hint.
void ResetGuess(GuessGame *game, int secret)
{
    *game = (GuessGame){ .secret = secret };
}

// Parse the whole guess before spending an attempt. A correct seventh guess wins.
RoundResult SubmitGuess(GuessGame *game, const char *input)
{
    if (game->attempts >= 7 || game->lastGuess == game->secret || input[0] == '\0') return ROUND_NONE;
    int value = 0;
    for (int i = 0; input[i] != '\0'; i++) {
        if (i >= GUESS_INPUT_SIZE - 1 || input[i] < '0' || input[i] > '9') return ROUND_NONE;
        value = value*10 + (input[i] - '0');
        if (value > 100) return ROUND_NONE;
    }
    if (value == 0) return ROUND_NONE;
    game->lastGuess = value;
    game->attempts++;
    if (value == game->secret) return ROUND_WIN;
    if (game->attempts == 7) return ROUND_LOSS;
    return ROUND_ACTIVE;
}

// Give a distance hint for the most recent valid incorrect guess.
const char *GuessTemperature(const GuessGame *game)
{
    int difference = game->secret - game->lastGuess;
    if (difference < 0) difference = -difference;
    if (difference <= 5) return "Hot";
    if (difference <= 15) return "Warm";
    return "Cold";
}

// Resolve one pair of choices using the three winning combinations.
RoundResult CompareHands(Hand player, Hand opponent)
{
    if (player == opponent) return ROUND_DRAW;
    if ((player == ROCK && opponent == SCISSORS) ||
        (player == PAPER && opponent == ROCK) ||
        (player == SCISSORS && opponent == PAPER)) return ROUND_WIN;
    return ROUND_LOSS;
}

// Start with eight pairs. The screen shuffles these sixteen positions once.
void ResetMemory(MemoryGame *game)
{
    *game = (MemoryGame){ .first = -1, .second = -1 };
    for (int card = 0; card < MEMORY_CARDS; card++) game->symbols[card] = card/2;
}

// Accept a single hidden card, then score one turn when two cards are chosen.
RoundResult PickCard(MemoryGame *game, int card, double now)
{
    if (card < 0 || card >= MEMORY_CARDS || game->matched[card] ||
        game->first == card || game->second >= 0 || game->turns >= 20) return ROUND_NONE;
    if (game->first < 0) {
        game->first = card;
        return ROUND_ACTIVE;
    }

    game->turns++;
    if (game->symbols[game->first] == game->symbols[card]) {
        game->matched[game->first] = true;
        game->matched[card] = true;
        game->first = -1;
        game->pairs++;
        if (game->pairs == MEMORY_CARDS/2) return ROUND_WIN;
        if (game->turns == 20) return ROUND_LOSS;
    } else {
        game->second = card;
        game->hideAt = now + 0.85;
    }
    return ROUND_ACTIVE;
}

// End the mismatch reveal without spending another turn.
RoundResult UpdateMemory(MemoryGame *game, double now)
{
    if (game->second < 0 || now < game->hideAt) return ROUND_ACTIVE;
    game->first = -1;
    game->second = -1;
    if (game->turns == 20) return ROUND_LOSS;
    return ROUND_ACTIVE;
}

// Parse one whitespace-delimited integer and reject overflow or joined tokens.
static bool ReadInteger(const char **cursor, long *value)
{
    if (**cursor != ' ' && **cursor != '\t') return false;
    while (**cursor == ' ' || **cursor == '\t') (*cursor)++;
    if ((**cursor < '0' || **cursor > '9') && **cursor != '+' && **cursor != '-') return false;
    errno = 0;
    char *end;
    *value = strtol(*cursor, &end, 10);
    if (end == *cursor || errno == ERANGE) return false;
    *cursor = end;
    return true;
}

// Read a small save completely before applying any of its fields.
static SaveStamp ReadSaveRecord(const char *path, Stats *stats)
{
    FILE *file = fopen(path, "rb");
    if (!file) return (SaveStamp){ .state = errno == ENOENT ? FILE_MISSING : FILE_UNREADABLE };
    char record[160];
    size_t size = fread(record, 1, sizeof(record), file);
    bool readError = ferror(file) != 0;
    if (fclose(file) != 0) readError = true;
    if (readError || size == sizeof(record)) return (SaveStamp){ .state = FILE_UNREADABLE };

    SaveStamp stamp = {FILE_INVALID, 14695981039346656037ULL};
    for (size_t i = 0; i < size; i++) {
        stamp.fingerprint ^= (unsigned char)record[i];
        stamp.fingerprint *= 1099511628211ULL;
    }
    if (memchr(record, '\0', size) != NULL) return stamp;
    record[size] = '\0';

    const char *cursor = record;
    long version;
    if (strncmp(cursor, "LUMI", 4) != 0) return stamp;
    cursor += 4;
    if (!ReadInteger(&cursor, &version)) return stamp;
    if (version > 1) {
        stamp.state = FILE_NEWER;
        return stamp;
    }
    if (version != 1) return stamp;

    int fields[4];
    for (int i = 0; i < 4; i++) {
        long value;
        if (!ReadInteger(&cursor, &value) || value < 0 || value > 100) return stamp;
        fields[i] = (int)value;
    }
    while (*cursor == ' ' || *cursor == '\t') cursor++;
    if (*cursor == '\r') cursor++;
    if (*cursor == '\n') cursor++;
    if (*cursor != '\0') return stamp;

    if (stats) *stats = (Stats){ fields[0], fields[1], fields[2], fields[3] };
    stamp.state = FILE_VALID;
    return stamp;
}

// Form one bounded path inside the selected save directory.
static bool FormatSavePath(char *path, size_t size, const char *directory, const char *suffix)
{
    int length = snprintf(path, size, "%s/pet_save.txt%s", directory, suffix);
    return length > 0 && (size_t)length < size;
}

// Prefer the primary, then last good backup, leaving the caller's defaults as needed.
LoadResult LoadSave(SaveStore *store, const char *directory, Stats *stats)
{
    *store = (SaveStore){0};
    if (!directory || !*directory ||
        !FormatSavePath(store->primary, sizeof(store->primary), directory, "") ||
        !FormatSavePath(store->backup, sizeof(store->backup), directory, ".bak") ||
        !FormatSavePath(store->temporary, sizeof(store->temporary), directory, ".tmp") ||
        !FormatSavePath(store->lock, sizeof(store->lock), directory, ".lock")) {
        store->lock[0] = '\0';
        return LOAD_READ_ONLY;
    }
    Stats primaryStats;
    Stats backupStats;
    store->expectedPrimary = ReadSaveRecord(store->primary, &primaryStats);
    store->expectedBackup = ReadSaveRecord(store->backup, &backupStats);
    SaveFileState primary = store->expectedPrimary.state;
    SaveFileState backup = store->expectedBackup.state;
    if (primary == FILE_VALID) *stats = primaryStats;
    else if (backup == FILE_VALID) *stats = backupStats;
    if (primary == FILE_NEWER || backup == FILE_NEWER) return LOAD_READ_ONLY;
    if (primary == FILE_VALID) return LOAD_PRIMARY;
    if (backup == FILE_VALID) return LOAD_BACKUP;
    if (primary == FILE_MISSING && backup == FILE_MISSING) return LOAD_DEFAULTS;
    return LOAD_DAMAGED;
}

// A stamp covers the content and the kind of record read from each slot.
static bool SameSaveStamp(SaveStamp a, SaveStamp b)
{
    return a.state == b.state && a.fingerprint == b.fingerprint;
}

// Write and validate a complete sibling file before changing the primary or backup.
static SaveResult ReplaceSave(SaveStore *store, Stats stats)
{
    SaveStamp primary = ReadSaveRecord(store->primary, NULL);
    SaveStamp backup = ReadSaveRecord(store->backup, NULL);
    if (primary.state == FILE_NEWER || backup.state == FILE_NEWER) return SAVE_READ_ONLY;
    if (primary.state == FILE_UNREADABLE || backup.state == FILE_UNREADABLE) return SAVE_ERROR;
    if (!SameSaveStamp(primary, store->expectedPrimary) || !SameSaveStamp(backup, store->expectedBackup)) {
        return SAVE_CONFLICT;
    }

    FILE *file = fopen(store->temporary, "wb");
    if (!file) return SAVE_ERROR;
    bool written = fprintf(file, "LUMI 1 %d %d %d %d\n", stats.hunger, stats.happiness,
                           stats.energy, stats.affection) > 0;
    if (fclose(file) != 0) written = false;
    SaveStamp replacement = ReadSaveRecord(store->temporary, NULL);
    if (!written || replacement.state != FILE_VALID) return SAVE_ERROR;

    // Each successful change updates the expected files, so the same request can retry.
    if (primary.state == FILE_VALID) {
        if (backup.state != FILE_MISSING) {
            if (remove(store->backup) != 0) return SAVE_ERROR;
            store->expectedBackup = (SaveStamp){ .state = FILE_MISSING };
        }
        if (rename(store->primary, store->backup) != 0) return SAVE_ERROR;
        store->expectedBackup = primary;
    } else if (primary.state == FILE_INVALID) {
        if (remove(store->primary) != 0) return SAVE_ERROR;
    }
    store->expectedPrimary = (SaveStamp){ .state = FILE_MISSING };
    if (rename(store->temporary, store->primary) != 0) return SAVE_ERROR;
    store->expectedPrimary = replacement;
    return SAVE_OK;
}

// Serialize writers with the Windows C runtime. Closing or exiting releases the lock.
SaveResult SaveSnapshot(SaveStore *store, Stats stats)
{
    if (!store->lock[0]) return SAVE_READ_ONLY;
    FILE *lock = _fsopen(store->lock, "ab", _SH_DENYRW);
    if (!lock) return SAVE_ERROR;
    SaveResult result = ReplaceSave(store, stats);
    fclose(lock);
    return result;
}
