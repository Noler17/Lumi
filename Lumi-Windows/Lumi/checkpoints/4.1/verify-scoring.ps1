$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$lumiTools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('lumi-model-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testDir | Out-Null
$testSource = Join-Path $testDir 'test-scoring.c'
$testExe = Join-Path $testDir 'test-scoring.exe'
try {
    @"
#include "pet.h"
#include <assert.h>
#include <stdio.h>

// Exercise all score transitions without any unrelated needs changes.
int main(void)
{
    Pet pet;
    InitPet(&pet);
    RoundResult round = ROUND_NONE;
    pet.stats.happiness = 60;
    assert(!FinishRound(&pet, &round, ROUND_QUIT) && pet.stats.happiness == 60);
    const int expected[] = {70, 57, 60, 58};
    for (RoundResult result = ROUND_WIN; result <= ROUND_QUIT; result++) {
        pet.stats.happiness = 60;
        StartRound(&round);
        assert(FinishRound(&pet, &round, result));
        assert(round == result && pet.stats.happiness == expected[result - ROUND_WIN]);
        for (int frame = 0; frame < 10; frame++) {
            assert(!FinishRound(&pet, &round, ROUND_QUIT));
            assert(pet.stats.happiness == expected[result - ROUND_WIN]);
        }
        StartRound(&round);
        assert(round == ROUND_ACTIVE && pet.stats.happiness == expected[result - ROUND_WIN]);
    }
    pet.stats.happiness = 99;
    assert(FinishRound(&pet, &round, ROUND_WIN) && pet.stats.happiness == 100);
    pet.stats.happiness = 1;
    StartRound(&round);
    assert(FinishRound(&pet, &round, ROUND_LOSS) && pet.stats.happiness == 0);
    puts("PASS scoring: selector, all four outcomes, replay, repeat close, and clamping.");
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

