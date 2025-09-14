# Windows-Search-Full-Index

A PowerShell script to prevent Windows from excluding folders to being indexed.

## Overview

Windows Search uses a background service to index files for faster lookup.  
For performance reasons, Microsoft has recently started to automatically exclude folders detected as repositories (such as Git or SVN) from indexing.
However, a bug causes not just the `.git` or `.svn` folders to be excluded, but their **parent folder** as well.  
This can be problematic for developers who use the repository folder as their working directory: any documents stored there will no longer be indexed and will not appear in Windows Search results.

## Workaround

Fortunately, there's a workaround. If a `.git` or `.svn` folder is **already present** in the list of excluded folders, then **the parent folder will no longer be automatically excluded.**

This script automates the process of adding these exclusion patterns to Windows Search. You can specify them using wildcards such as `D:\*\.git\` in a `.searchignore` file located in the same folder as the script.

Note that setting exclusion patterns using Local Group Policy **will not fix the bug** in Windows Search. It has to be done like this script does it. 

---

## Usage

1. Start from a clean slate, no indexed locations. Backup your registry now.
2. Edit the provided `.searchignore` file with your wildcard patterns, one per line.  
   Make sure to include eg. `D:\*\.git\` to fix the bug that excludes parent repos.  
3. Run the script as Administrator
   ```powershell
   # From an elevated prompt
   .\Windows-Search-Exceptions.ps1
   ```

This should add the rules. You may add your indexed locations now.  
Git repos and your other wildcard patterns won't be excluded anymore.

## How it works

Running from an elevated prompt the script has permission to register a scheduled task that will run it as the SYSTEM account.
This is necessary because the inclusion/exclusion list is stored in a **protected key** of the Windows Registry:

```
Computer\HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows Search\CrawlScopeManager\Windows\SystemIndex\WorkingSetRules
```

The task is run on-demand as SYSTEM and sets the required data under the `WorkingSetRules` key in the registry, based on the lines in `.searchignore`.

---

## Disclaimer

This script helps ensure your development files remain visible and searchable in Windows.

This script modifies sensitive keys of the Windows Registry and should be used with caution.  
Ensure you have a backup or system restore point before proceeding.  
Use at your own risk — the author is not responsible for any damage or data loss resulting from its use.

## TODO

- [ ] #todo Request elevation
- [ ] #todo ConfirmImpact High
- [ ] #todo Is Rebuild index necessary? I see that it added Start Menu, Users minus AppData...
