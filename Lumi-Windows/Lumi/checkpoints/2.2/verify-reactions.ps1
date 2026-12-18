$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$lumiTools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('lumi-model-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testDir | Out-Null
$testSource = Join-Path $testDir 'test-reactions.c'
$testExe = Join-Path $testDir 'test-reactions.exe'
try {
    @"
#include "pet.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

// Compare the most important reaction first at each needs boundary.
static void VerifyNeeds(void)
{
    Pet pet;
    InitPet(&pet);
    pet.stats.hunger = 69;
    assert(ChooseMood(&pet) == MOOD_COMFORTABLE);
    pet.stats.hunger = 70;
    assert(ChooseMood(&pet) == MOOD_HUNGRY);
    pet.stats.energy = 20;
    assert(ChooseMood(&pet) == MOOD_HUNGRY);
    pet.stats.hunger = 69;
    assert(ChooseMood(&pet) == MOOD_TIRED);
    pet.stats.energy = 21;
    pet.stats.affection = pet.stats.happiness = 30;
    assert(ChooseMood(&pet) == MOOD_COMFORTABLE);
    pet.stats.affection = 29;
    assert(ChooseMood(&pet) == MOOD_LONELY);
    pet.stats.affection = 75;
    pet.stats.happiness = 29;
    assert(ChooseMood(&pet) == MOOD_LONELY);
    pet.stats.happiness = 59;
    assert(ChooseMood(&pet) == MOOD_COMFORTABLE);
    pet.stats.happiness = 60;
    assert(ChooseMood(&pet) == MOOD_AFFECTIONATE);
    pet.stats.affection = 74;
    assert(ChooseMood(&pet) == MOOD_COMFORTABLE);
    pet.sleeping = true;
    pet.stats.hunger = 100;
    assert(strcmp(MoodMessage(ChooseMood(&pet)), "Zzz...") == 0);
}

// Compare the same samples under different needs.
static int CountChoice(Pet pet, int energy, int hunger, IdleChoice choice)
{
    pet.stats.energy = energy;
    pet.stats.hunger = hunger;
    int count = 0;
    for (int sample = 0; sample < 100; sample++) {
        if (ChooseIdle(&pet, sample) == choice) count++;
    }
    return count;
}

// Verify inclusive click boundaries, sleep priority and the separate reward timer.
int main(void)
{
    VerifyNeeds();
    Pet pet;
    ClickHistory history;
    InitPet(&pet);
    InitClickHistory(&history);
    pet.stats.hunger = 70;
    assert(ReactToClick(&pet, &history, 0.0) == MOOD_HUNGRY);
    assert(ReactToClick(&pet, &history, 1.0) == MOOD_HUNGRY);
    assert(ReactToClick(&pet, &history, 2.0) == MOOD_HUNGRY);
    assert(ReactToClick(&pet, &history, 3.0) == MOOD_ANNOYED);
    assert(pet.stats.affection == 51);
    pet.sleeping = true;
    assert(ReactToClick(&pet, &history, 3.1) == MOOD_SLEEPING);
    assert(history.count == 0 && pet.stats.affection == 51);
    WakePet(&pet);

    InitPet(&pet);
    InitClickHistory(&history);
    ReactToClick(&pet, &history, 0.0);
    ReactToClick(&pet, &history, 1.0);
    ReactToClick(&pet, &history, 2.0);
    assert(ReactToClick(&pet, &history, 3.01) == MOOD_COMFORTABLE);
    ReactToClick(&pet, &history, 9.0);
    assert(pet.stats.affection == 51);
    ReactToClick(&pet, &history, 10.0);
    assert(pet.stats.affection == 52);

    int tiredNaps = CountChoice(pet, 15, 20, IDLE_NAP);
    int restedNaps = CountChoice(pet, 80, 20, IDLE_NAP);
    int hungryFood = CountChoice(pet, 80, 80, IDLE_FOOD);
    int fullFood = CountChoice(pet, 80, 20, IDLE_FOOD);
    assert(tiredNaps > restedNaps && hungryFood > fullFood);
    printf("PASS simulated reaction thresholds, priority, cooldown and click window.\n");
    printf("PASS identical idle samples: naps %d vs %d, food requests %d vs %d.\n",
           tiredNaps, restedNaps, hungryFood, fullFood);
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

