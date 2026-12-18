$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$lumiTools = 'C:/Users/NOOHH/AppData/Local/LumiTools'
$testDir = Join-Path ([IO.Path]::GetTempPath()) ('lumi-model-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $testDir | Out-Null
$testSource = Join-Path $testDir 'test-save.c'
$testExe = Join-Path $testDir 'test-save.exe'
try {
    @"
#include "pet.h"
#include <assert.h>
#include <share.h>
#include <stdio.h>

// Put disposable fixture data into one explicitly selected file.
static void Put(const char *path, const char *text)
{
    FILE *file = fopen(path, "wb");
    assert(file);
    assert(fputs(text, file) >= 0);
    assert(fclose(file) == 0);
}

// Check all four saved values, including values that differ from defaults.
static void Expect(Stats actual, Stats expected)
{
    assert(actual.hunger == expected.hunger && actual.happiness == expected.happiness);
    assert(actual.energy == expected.energy && actual.affection == expected.affection);
}

// Run actual Windows file tests using a private temporary directory passed by the harness.
int main(int argc, char **argv)
{
    assert(argc == 2);
    const char *directory = argv[1];
    SaveStore store;
    Stats defaults = {20, 75, 80, 50};
    Stats first = {1, 2, 3, 4};
    Stats second = {100, 0, 99, 50};
    Stats actual = defaults;
    assert(LoadSave(&store, directory, &actual) == LOAD_DEFAULTS);
    Expect(actual, defaults);
    assert(SaveSnapshot(&store, first) == SAVE_OK);
    assert(LoadSave(&store, directory, &actual) == LOAD_PRIMARY);
    Expect(actual, first);
    assert(SaveSnapshot(&store, second) == SAVE_OK);
    assert(LoadSave(&store, directory, &actual) == LOAD_PRIMARY);
    Expect(actual, second);
    const char *broken[] = {
        "LUMI 1 1 2", "LUMI 1 1 2 3 4 extra", "LUMI 1 1 2 3 2147483648000",
        "LUMI 1 1 2 3 101", "LUMI 0 1 2 3 4", "LUMI 1 1 2 3\n4",
        "LUMI 1 1 2 3 -1", "LUMI 1 1 2 3 4\n\n"
    };
    for (size_t i = 0; i < sizeof(broken)/sizeof(broken[0]); i++) {
        Put(store.primary, broken[i]);
        assert(LoadSave(&store, directory, &actual) == LOAD_BACKUP);
        Expect(actual, first);
    }
    assert(remove(store.primary) == 0);
    Put(store.temporary, "LUMI 1 55 55 55 55\n");
    assert(LoadSave(&store, directory, &actual) == LOAD_BACKUP);
    Expect(actual, first);
    assert(SaveSnapshot(&store, second) == SAVE_OK);
    assert(LoadSave(&store, directory, &actual) == LOAD_PRIMARY);
    Expect(actual, second);

    // A different writer's record and a newer format both survive a save attempt.
    Put(store.primary, "LUMI 1 27 28 29 30\r\n");
    assert(SaveSnapshot(&store, first) == SAVE_CONFLICT);
    assert(LoadSave(&store, directory, &actual) == LOAD_PRIMARY);
    Expect(actual, (Stats){27, 28, 29, 30});
    Put(store.primary, "LUMI 2 future-format\n");
    assert(LoadSave(&store, directory, &actual) == LOAD_READ_ONLY);
    assert(SaveSnapshot(&store, second) == SAVE_READ_ONLY);
    assert(LoadSave(&store, directory, &actual) == LOAD_READ_ONLY);

    // Actual sharing denial leaves the original files intact during both attempts.
    Put(store.primary, "LUMI 1 1 2 3 4\n");
    assert(LoadSave(&store, directory, &actual) == LOAD_PRIMARY);
    FILE *denied = _fsopen(store.lock, "ab", _SH_DENYRW);
    assert(denied);
    assert(SaveSnapshot(&store, second) == SAVE_ERROR);
    assert(SaveSnapshot(&store, second) == SAVE_ERROR);
    assert(fclose(denied) == 0);
    assert(SaveSnapshot(&store, second) == SAVE_OK);
    assert(LoadSave(&store, directory, &actual) == LOAD_PRIMARY);
    Expect(actual, second);
    assert(remove(store.primary) == 0);
    assert(LoadSave(&store, directory, &actual) == LOAD_BACKUP);
    Expect(actual, first);
    assert(remove(store.backup) == 0);
    assert(remove(store.lock) == 0);
    puts("PASS Windows files: first run, exact round trip, eight malformed fixtures, backup, interrupted promotion, changed writer, future format and two actual sharing failures followed by retry.");
    return 0;
}
"@ | Set-Content -LiteralPath $testSource -Encoding ascii
    & "$lumiTools/w64devkit/bin/gcc.exe" -std=c11 -Wall -Wextra -Werror -I $source $testSource (Join-Path $source 'pet.c') -o $testExe
    if ($LASTEXITCODE) { throw 'Model test compilation failed' }
    & $testExe $testDir
    if ($LASTEXITCODE) { throw 'Model test executable failed' }
} finally {
    Remove-Item -LiteralPath $testSource, $testExe -ErrorAction SilentlyContinue
}

