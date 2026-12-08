# msx-tools
Collection of MSX tools

## di
Fork of directory listing tool https://github.com/bladeba/MSX/blob/master/SRC/DI.v.011.asm by Victor Martinez.

Nextor is required

Related files
* `di.asm` : source code
* `di.com` : resulting binary created by SjASMPlus

Changes:
* Compatibility fix for Nextor 3
* Reverse engineered the print speed improvements from v0.20
* Added `/W` switch for `dir/w` like output (dirs first and sorted alphabetically)
* Added `/d` for directories only
* Invert `/p` pause function, default off
* Display files with '$' in name correctly
* fixed showing longname of previous file if filename was only a truncated longname

## deltree
For recursively deleting files and directories.
Inspired by the old MS-DOS "delete tree" tool, asks for confirmation without `/Y`

⚠️ Of course be careful, as it is a very powerful tool. It has some guardrails like confirmation by default and you can't delete the root dir.

MSX-DOS2/Nextor is required

Related files
* `deltree.asm` : source code
* `deltree.com` : resulting binary created by SjASMPlus
 
#### mv
A more Unix like 'move' command.
- When in same directory uses _RENAME.
- When on same drive, other directory uses _MOVE. If the name changes too, it renames first and moves second, and puts the old name back if the move fails.
- Move to other drive means copy the file, then delete the source. A failed copy removes the partial destination. Date, time and the read-only/hidden/system attributes are kept.
- Errors are reported per item and the run carries on. The exit code is 1 if anything failed.

Related files
* `mv.asm` : source code
* `mv.com` : resulting binary created by SjASMPlus
