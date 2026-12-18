#ifndef LUMI_PET_H
#define LUMI_PET_H

#include <stdbool.h>

typedef struct {
    int hunger;
    int happiness;
    int energy;
    int affection;
} Stats;

typedef struct {
    Stats stats;
    double hungerSeconds;
    double happinessSeconds;
    double energySeconds;
    double sleepSeconds;
    double neglectSeconds;
    bool sleeping;
} Pet;

typedef enum {
    MOOD_COMFORTABLE, MOOD_SLEEPING, MOOD_ANNOYED, MOOD_HUNGRY,
    MOOD_TIRED, MOOD_LONELY, MOOD_AFFECTIONATE
} Mood;

typedef struct {
    double times[4];
    int count;
    double lastAffection;
} ClickHistory;

typedef enum { IDLE_REST, IDLE_WALK, IDLE_NAP, IDLE_FOOD } IdleChoice;

typedef enum { CARE_FEED, CARE_PLAY, CARE_SLEEP } CareAction;
typedef enum {
    CARE_ACCEPTED, CARE_ALREADY_FULL, CARE_TOO_TIRED,
    CARE_ALREADY_ASLEEP, CARE_FULLY_RESTED
} CareResult;

typedef enum { ROUND_NONE, ROUND_ACTIVE, ROUND_WIN, ROUND_LOSS, ROUND_DRAW, ROUND_QUIT } RoundResult;

enum { TIC_CELLS = 9, GUESS_INPUT_SIZE = 8, MEMORY_CARDS = 16 };

typedef struct { int cells[TIC_CELLS]; } TicTacToe;

typedef struct {
    int secret;
    int attempts;
    int lastGuess;
} GuessGame;

typedef enum { ROCK, PAPER, SCISSORS } Hand;

typedef struct {
    int symbols[MEMORY_CARDS];
    bool matched[MEMORY_CARDS];
    int first;
    int second;
    int pairs;
    int turns;
    double hideAt;
} MemoryGame;

typedef enum {
    FILE_MISSING, FILE_VALID, FILE_INVALID, FILE_NEWER, FILE_UNREADABLE
} SaveFileState;

typedef struct {
    SaveFileState state;
    unsigned long long fingerprint;
} SaveStamp;

typedef struct {
    char primary[1024];
    char backup[1024];
    char temporary[1024];
    char lock[1024];
    SaveStamp expectedPrimary;
    SaveStamp expectedBackup;
} SaveStore;

typedef enum { LOAD_DEFAULTS, LOAD_PRIMARY, LOAD_BACKUP, LOAD_DAMAGED, LOAD_READ_ONLY } LoadResult;
typedef enum { SAVE_OK, SAVE_ERROR, SAVE_CONFLICT, SAVE_READ_ONLY } SaveResult;

void InitPet(Pet *pet);
void AdvanceNeeds(Pet *pet, double frameSeconds, bool paused, bool demo);
void RecordInteraction(Pet *pet);
void WakePet(Pet *pet);
int ClampStat(int value);
void InitClickHistory(ClickHistory *history);
Mood ChooseMood(const Pet *pet);
Mood ReactToClick(Pet *pet, ClickHistory *history, double now);
const char *MoodMessage(Mood mood);
IdleChoice ChooseIdle(const Pet *pet, int sample);
CareResult ApplyCare(Pet *pet, CareAction action);
void StartRound(RoundResult *round);
bool FinishRound(Pet *pet, RoundResult *round, RoundResult outcome);
void ResetTicTacToe(TicTacToe *game);
int CountEmptySquares(const TicTacToe *game);
int FindEmptySquare(const TicTacToe *game, int choice);
RoundResult PlayTicTacToe(TicTacToe *game, int cell, int mark);
void ResetGuess(GuessGame *game, int secret);
RoundResult SubmitGuess(GuessGame *game, const char *input);
const char *GuessTemperature(const GuessGame *game);
RoundResult CompareHands(Hand player, Hand opponent);
void ResetMemory(MemoryGame *game);
RoundResult PickCard(MemoryGame *game, int card, double now);
RoundResult UpdateMemory(MemoryGame *game, double now);
LoadResult LoadSave(SaveStore *store, const char *directory, Stats *stats);
SaveResult SaveSnapshot(SaveStore *store, Stats stats);

#endif
