$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$lumiTools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('lumi-model-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testDir | Out-Null
$testSource = Join-Path $testDir 'test-care.c'
$testExe = Join-Path $testDir 'test-care.exe'
try {
    @"
#include "pet.h"
#include <assert.h>
#include <stdio.h>

// Test care deltas and refusal boundaries without a clock tick.
int main(void)
{
    Pet pet;
    InitPet(&pet);
    pet.stats.hunger = 80;
    assert(ApplyCare(&pet, CARE_FEED) == CARE_ACCEPTED);
    assert(pet.stats.hunger == 55 && pet.stats.affection == 52);
    pet.stats.hunger = 1;
    pet.stats.energy = 0;
    pet.sleeping = true;
    assert(ApplyCare(&pet, CARE_FEED) == CARE_ACCEPTED);
    assert(pet.stats.hunger == 0 && pet.stats.affection == 54 && !pet.sleeping);
    assert(ApplyCare(&pet, CARE_FEED) == CARE_ALREADY_FULL);
    assert(pet.stats.affection == 54);

    pet.stats.energy = 20;
    assert(ApplyCare(&pet, CARE_PLAY) == CARE_TOO_TIRED);
    assert(pet.stats.happiness == 75 && pet.stats.affection == 54 && pet.stats.energy == 20);
    pet.stats.energy = 21;
    assert(ApplyCare(&pet, CARE_PLAY) == CARE_ACCEPTED);
    assert(pet.stats.happiness == 90 && pet.stats.affection == 57 && pet.stats.energy == 11);

    pet.stats.energy = 100;
    assert(ApplyCare(&pet, CARE_SLEEP) == CARE_FULLY_RESTED);
    pet.stats.energy = 99;
    assert(ApplyCare(&pet, CARE_SLEEP) == CARE_ACCEPTED);
    pet.sleepSeconds = 59;
    assert(ApplyCare(&pet, CARE_SLEEP) == CARE_ALREADY_ASLEEP);
    assert(pet.sleepSeconds == 59);
    AdvanceNeeds(&pet, 1.0, false, false);
    assert(pet.stats.energy == 100 && !pet.sleeping);
    puts("PASS care logic: feed 80 and 1, zero hunger and energy, play 20 and 21, sleep 99 and 100, repeated sleep and recovery.");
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

