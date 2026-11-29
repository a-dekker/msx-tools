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
