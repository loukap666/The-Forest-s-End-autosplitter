state("The Forest's End") {}

startup
{
    // Scans for GameManager class
    vars.scanTarget = new SigScanTarget(133, "55 48 8B EC 48 83 EC ?? 48 89 75 ?? 48 8B F1 48 B8 ?? ?? ?? ?? ?? ?? ?? ?? 48 8B 08 33 D2 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 85 C0 74 ?? 48 8B CE 48 8D 6D ?? 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 48 8B C8 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 E9 ?? ?? ?? ?? 48 8B CE ?? ?? ?? 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 48 8B C8 33 D2 83 38 ?? ?? ?? ?? 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 48 B8 ?? ?? ?? ?? ?? ?? ?? ?? 48 89 30 48 89 45 ?? 48 B9 ?? ?? ?? ?? ?? ?? ?? ?? 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 48 8B 45 ?? 48 8B CE 48 8D 6D ?? 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 48 8B C8 49 BB ?? ?? ?? ?? ?? ?? ?? ?? 41 FF D3 48 8B 75 ?? 48 8D 65 ?? 5D C3 00 00 00 01 04 ?? 05 ?? ?? ?? ?? 00 00 00 00 00 00 00 00 48 83 EC");
    vars.scan = new Func<SigScanTarget, Process, IntPtr>((target, g) => {
        IntPtr ptr = IntPtr.Zero;
    foreach (var page in g.MemoryPages())
    {
        var scanner = new SignatureScanner(g, page.BaseAddress, (int)page.RegionSize);
        if (ptr == IntPtr.Zero)
        {
            ptr = scanner.Scan(target);
        }
        if (ptr != IntPtr.Zero)
        {
            return (IntPtr) BitConverter.ToInt64(g.ReadBytes(ptr, 8), 0);
        }
    };
    return ptr;      //returns null pointer if it didn't find anything
    });

    settings.Add("splits", true);
    settings.Add("transformation", true, "split on transformation", "splits");
    settings.Add("wall_jump", true, "split on getting wall jump", "splits");
    settings.Add("drill", true, "split on getting drill", "splits");
    settings.Add("saw", true, "split on getting sawblade", "splits");
    settings.Add("damage", true, "split on getting damage upgrade", "splits");
    settings.Add("load_removal", true, "activates load removal");
    settings.SetToolTip("load_removal", "pauses timer when in loading zones");
}

init
{
    vars.watchers = new MemoryWatcherList();
    IntPtr instancePtr = vars.scan(vars.scanTarget, game);
    vars.watchers.Add(new MemoryWatcher<bool>(new DeepPointer(instancePtr, 0x80)) { Name = "SceneChangeInProgress" });
    vars.watchers.Add(new MemoryWatcher<bool>(new DeepPointer(instancePtr, 0x86)) { Name = "CanWallJump" });
    vars.watchers.Add(new MemoryWatcher<bool>(new DeepPointer(instancePtr, 0x88)) { Name = "CanDrillAttack" });
    vars.watchers.Add(new MemoryWatcher<bool>(new DeepPointer(instancePtr, 0x89)) { Name = "CanSawbladeAttack" });
    vars.watchers.Add(new MemoryWatcher<bool>(new DeepPointer(instancePtr, 0x85)) { Name = "PlayerTransformed" });
    // ItemTupes are: HealthUpgrade = 0, HoverUpgrade = 1, DamageUpgrade = 2, WallJumpAbility = 3, DrillAbility = 4, SawbladeAbility = 5, Lore = 6, Prototype = 7
    vars.watchers.Add(new MemoryWatcher<Int32>(new DeepPointer(instancePtr, 0x40, 0x38, 0x28, 0x20, 0x30)) { Name = "ItemType" });
    // States are: NotPaused = 0, PausedOnPauseMenu = 1, PausedOnDebugMenu = 2, PausedOnSettingsMenu = 3, PausedOnItemPopup = 4, BackToMainMenu = 5
    vars.watchers.Add(new MemoryWatcher<Int32>(new DeepPointer(instancePtr, 0x40, 0xc0)) { Name = "CurrentState" });
    vars.Start = true;
}

start
{
    return vars.watchers["SceneChangeInProgress"].Current && vars.Start;
}

split
{
    if (settings["transformation"] && vars.Transformation)
    {
        return true;
    }
    if (settings["wall_jump"] && vars.WallJump)
    {
        return true;
    }
    if (settings["drill"] && vars.Drill)
    {
        return true;
    }
    if (settings["saw"] && vars.Saw)
    {
        return true;
    }
    if (settings["damage"] && vars.Damage)
    {
        return true;
    }
    return false;
}

update
{
    vars.watchers.UpdateAll(game);

    vars.Transformation = vars.watchers["PlayerTransformed"].Current && !vars.watchers["PlayerTransformed"].Old;
    vars.WallJump = vars.watchers["CanWallJump"].Current && (vars.watchers["ItemType"].Current==3 && vars.watchers["ItemType"].Old!=3);
    vars.Drill = vars.watchers["CanDrillAttack"].Current && (vars.watchers["ItemType"].Current==4 && vars.watchers["ItemType"].Old!=4);
    vars.Saw = vars.watchers["CanSawbladeAttack"].Current && (vars.watchers["ItemType"].Current==5 && vars.watchers["ItemType"].Old!=5);
    vars.Damage = vars.watchers["ItemType"].Current==2 && vars.watchers["ItemType"].Old!=2;

    if (vars.watchers["CurrentState"].Current == 5 &&
        !vars.watchers["SceneChangeInProgress"].Current)
    {
        vars.Start = true;
    }
}

isLoading
{
    if (settings["load_removal"])
    {
        return vars.watchers["SceneChangeInProgress"].Current;
    }
    return false;
}

reset
{
    vars.Start = false;
    return vars.watchers["CurrentState"].Current==5 && vars.watchers["CurrentState"].Old != 5;
}
