$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$lumiTools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('lumi-model-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testDir | Out-Null
$testSource = Join-Path $testDir 'test-needs.c'
$testExe = Join-Path $testDir 'test-needs.exe'
try {
    @"
#include "pet.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>

// Feed a fixed sequence of simulated frame times into the production clock.
static void Simulate(Pet *pet, int seconds, int fps, bool demo)
{
    for (int frame = 0; frame < seconds*fps; frame++) {
        AdvanceNeeds(pet, 1.0/fps, false, demo);
    }
}

// Check the four needs in the same order used by the Stats screen.
static void Expect(const Pet *pet, int hunger, int happiness, int energy, int affection)
{
    Stats stats = pet->stats;
    assert(stats.hunger == hunger && stats.happiness == happiness);
    assert(stats.energy == energy && stats.affection == affection);
}

// Exercise time boundaries without setting Windows time or waiting 30 minutes.
int main(void)
{
    for (int fps = 30; fps <= 60; fps += 30) {
        Pet pet;
        InitPet(&pet);
        Simulate(&pet, 1800, fps, false);
        Expect(&pet, 30, 69, 65, 49);
        InitPet(&pet);
        Simulate(&pet, 1740, fps, false);
        RecordInteraction(&pet);
        Simulate(&pet, 60, fps, false);
        Expect(&pet, 30, 69, 65, 50);
        InitPet(&pet);
        pet.sleeping = true;
        Simulate(&pet, 240, fps, false);
        Expect(&pet, 21, 75, 100, 50);
        assert(!pet.sleeping && pet.sleepSeconds == 0.0);

        InitPet(&pet);
        Simulate(&pet, 119, fps, false);
        Pet normal = pet;
        for (int frame = 0; frame < 10*fps; frame++) {
            AdvanceNeeds(&pet, 1.0/fps, true, false);
        }
        AdvanceNeeds(&pet, 8*3600.0, false, false);
        Expect(&pet, 20, 75, 80, 50);
        assert(pet.energySeconds == normal.energySeconds);
        Simulate(&pet, 1, fps, false);
        Expect(&pet, 20, 75, 79, 50);

        InitPet(&pet);
        Simulate(&pet, 30, fps, true);
        Expect(&pet, 30, 69, 65, 49);
        pet = normal;
        Expect(&pet, 20, 75, 80, 50);
        assert(fabs(pet.energySeconds - 119.0) < 1e-7);
        Simulate(&pet, 1, fps, false);
        Expect(&pet, 20, 75, 79, 50);

        pet.stats = (Stats){100, 0, 0, 0};
        Simulate(&pet, 1800, fps, false);
        Expect(&pet, 100, 0, 0, 0);
        pet.stats.energy = 99;
        pet.sleeping = true;
        Simulate(&pet, 60, fps, false);
        Expect(&pet, 100, 0, 100, 0);
        printf("PASS simulated %d FPS: awake, interaction, sleep, pause, suspend, demo, snapshot and limits.\n", fps);
    }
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
