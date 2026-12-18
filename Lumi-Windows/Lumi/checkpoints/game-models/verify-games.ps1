$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$lumiTools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('lumi-model-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testDir | Out-Null
$testSource = Join-Path $testDir 'test-games.c'
$testExe = Join-Path $testDir 'test-games.exe'
try {
    @"
#include "pet.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

// Apply each outcome through the common production scorer, including quitting.
static void ExpectScore(RoundResult result, int expected)
{
    Pet pet;
    InitPet(&pet);
    pet.stats.happiness = 60;
    RoundResult round;
    StartRound(&round);
    assert(FinishRound(&pet, &round, result));
    for (int frame = 0; frame < 10; frame++) assert(!FinishRound(&pet, &round, ROUND_QUIT));
    assert(pet.stats.happiness == expected);
    StartRound(&round);
    assert(round == ROUND_ACTIVE && pet.stats.happiness == expected);
}

// Exercise every line, last-move ordering and valid AI choices.
static void VerifyTicTacToe(void)
{
    int lines[8][3] = {
        {0, 1, 2}, {3, 4, 5}, {6, 7, 8},
        {0, 3, 6}, {1, 4, 7}, {2, 5, 8},
        {0, 4, 8}, {2, 4, 6}
    };
    TicTacToe game;
    for (int i = 0; i < 8; i++) {
        ResetTicTacToe(&game);
        assert(PlayTicTacToe(&game, lines[i][0], 1) == ROUND_ACTIVE);
        assert(PlayTicTacToe(&game, lines[i][0], -1) == ROUND_NONE);
        assert(PlayTicTacToe(&game, lines[i][1], 1) == ROUND_ACTIVE);
        assert(PlayTicTacToe(&game, lines[i][2], 1) == ROUND_WIN);
    }
    game = (TicTacToe){{1, -1, -1, -1, 1, 1, 1, -1, 0}};
    assert(FindEmptySquare(&game, 0) == 8 && FindEmptySquare(&game, 1) == -1);
    ExpectScore(PlayTicTacToe(&game, 8, 1), 70);
    game = (TicTacToe){{1, -1, 1, 1, -1, -1, -1, 1, 0}};
    ExpectScore(PlayTicTacToe(&game, 8, 1), 60);
    game = (TicTacToe){{-1, -1, 0, 1, 0, 1, 0, 0, 0}};
    ExpectScore(PlayTicTacToe(&game, 2, -1), 57);
    ExpectScore(ROUND_QUIT, 58);
    ResetTicTacToe(&game);
    assert(CountEmptySquares(&game) == 9 && PlayTicTacToe(&game, -1, 1) == ROUND_NONE);
    puts("PASS Tic-Tac-Toe: eight lines, occupied, AI, last-cell win, draw, loss and replay.");
}

// Check legal inputs, inclusive hint distances and both seventh-attempt outcomes.
static void VerifyGuess(void)
{
    GuessGame game;
    ResetGuess(&game, 50);
    const char *values[] = {"45", "44", "35", "34", "1", "100"};
    const char *hints[] = {"Hot", "Warm", "Warm", "Cold", "Cold", "Cold"};
    const char *invalid[] = {"x", "", "0", "-1", "101", "99999999999999", "00000001"};
    for (int i = 0; i < 7; i++) assert(SubmitGuess(&game, invalid[i]) == ROUND_NONE);
    assert(game.attempts == 0);
    for (int i = 0; i < 6; i++) {
        assert(SubmitGuess(&game, values[i]) == ROUND_ACTIVE);
        assert(strcmp(GuessTemperature(&game), hints[i]) == 0);
    }
    ExpectScore(SubmitGuess(&game, "50"), 70);
    assert(game.attempts == 7);
    ResetGuess(&game, 50);
    for (int i = 0; i < 6; i++) assert(SubmitGuess(&game, "51") == ROUND_ACTIVE);
    ExpectScore(SubmitGuess(&game, "51"), 57);
    assert(SubmitGuess(&game, "50") == ROUND_NONE);
    ExpectScore(ROUND_QUIT, 58);
    ResetGuess(&game, 1);
    assert(game.attempts == 0 && game.lastGuess == 0 && SubmitGuess(&game, "1") == ROUND_WIN);
    ResetGuess(&game, 100);
    assert(SubmitGuess(&game, "100") == ROUND_WIN);
    puts("PASS Guess: hint edges, invalid inputs, 1 and 100, attempt seven win/loss and replay.");
}

// Check the whole outcome table and score each reachable result.
static void VerifyHands(void)
{
    const RoundResult expected[3][3] = {
        {ROUND_DRAW, ROUND_LOSS, ROUND_WIN},
        {ROUND_WIN, ROUND_DRAW, ROUND_LOSS},
        {ROUND_LOSS, ROUND_WIN, ROUND_DRAW}
    };
    for (Hand player = ROCK; player <= SCISSORS; player++) {
        for (Hand pet = ROCK; pet <= SCISSORS; pet++) {
            RoundResult result = CompareHands(player, pet);
            assert(result == expected[player][pet]);
            ExpectScore(result, result == ROUND_WIN ? 70 : (result == ROUND_LOSS ? 57 : 60));
        }
    }
    ExpectScore(ROUND_QUIT, 58);
    puts("PASS Rock-Paper-Scissors: nine combinations and all shared outcomes.");
}

// Verify blocked input and both legal resolutions of turn twenty.
static void VerifyMemory(void)
{
    MemoryGame game;
    ResetMemory(&game);
    for (int i = 0; i < 8; i++) {
        assert(game.symbols[2*i] == i && game.symbols[2*i + 1] == i);
    }
    assert(PickCard(&game, 0, 0.0) == ROUND_ACTIVE);
    assert(PickCard(&game, 0, 0.0) == ROUND_NONE && game.turns == 0);
    assert(PickCard(&game, 2, 1.0) == ROUND_ACTIVE && game.turns == 1);
    assert(PickCard(&game, 1, 1.2) == ROUND_NONE);
    assert(UpdateMemory(&game, 1.8) == ROUND_ACTIVE && game.second == 2);
    ExpectScore(ROUND_QUIT, 58);
    assert(UpdateMemory(&game, 2.0) == ROUND_ACTIVE && game.second == -1);
    assert(PickCard(&game, 0, 2.0) == ROUND_ACTIVE);
    assert(PickCard(&game, 1, 2.0) == ROUND_ACTIVE);
    assert(PickCard(&game, 0, 2.0) == ROUND_NONE);
    for (int i = 1; i < 7; i++) {
        assert(PickCard(&game, 2*i, 3.0) == ROUND_ACTIVE);
        assert(PickCard(&game, 2*i + 1, 3.0) == ROUND_ACTIVE);
    }
    game.turns = 19;
    assert(PickCard(&game, 14, 4.0) == ROUND_ACTIVE);
    ExpectScore(PickCard(&game, 15, 4.0), 70);
    assert(game.pairs == 8 && game.turns == 20);
    ResetMemory(&game);
    assert(game.turns == 0 && game.first == -1 && game.pairs == 0);
    game.turns = 19;
    PickCard(&game, 0, 5.0);
    assert(PickCard(&game, 2, 5.0) == ROUND_ACTIVE && game.turns == 20);
    ExpectScore(UpdateMemory(&game, 6.0), 57);
    puts("PASS Memory: eight pairs, duplicate and matched cards, mismatch lock, quit, replay and turn twenty.");
}

// Run all games against fixed choices and elapsed inputs.
int main(void)
{
    VerifyTicTacToe();
    VerifyGuess();
    VerifyHands();
    VerifyMemory();
    return 0;
}
"@ | Set-Content -LiteralPath $testSource -Encoding ascii
    & "$lumiTools/w64devkit/bin/gcc.exe" -std=c11 -Wall -Wextra -Werror -I $source $testSource (Join-Path $source 'pet.c') -o $testExe
    if ($LASTEXITCODE) { throw 'Model test compilation failed' }
    & $testExe
    if ($LASTEXITCODE) { throw 'Model test executable failed' }
} finally {
    Remove-Item -LiteralPath $testSource, $testExe -ErrorAction SilentlyContinue
}

