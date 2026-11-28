;*** DELTREE v0.1 - delete a directory and everything below it
;
; Only for MSX-DOS2 / Nextor.
; Compiled with SjASMPlus (same as DI.COM)
;
; Usage:  DELTREE [Drive:]path [/Y]
;
; Method: chdir into the directory, delete every file, recurse into every
;         subdirectory (chdir name, empty it, chdir .., delete name) and finally
;         delete the directory itself from the original current directory.
;
; ***************************************************************************
; * The function numbers marked VERIFY come from memory and must be checked  *
; * against the MSX-DOS2 Function Call reference before this tool is used on *
; * a disk that matters. Numbers also used by DI.COM are known to be good.   *
; ***************************************************************************

; ASCII Code
BSLASH  equ 05Ch ; "\" (avoid escape handling of the assembler)
LF  equ 0ah
CR  equ 0dh

BDOS  equ 00005h
DMA equ 00080h

; DOS functions
_CONOUT equ 002h
_STROUT equ 009h
_CONIN  equ 001h  ; wait for key, with echo
_SELDSK equ 00Eh  ; select default drive, E = drive (0=A:)
_CURDRV equ 019h  ; get default drive -> A
_FFIRST equ 040h  ; used by DI.COM
_FNEXT  equ 041h  ; used by DI.COM
_DELETE equ 04Dh  ; VERIFY. delete file or empty directory, DE = ASCIIZ name
_ATTR equ 050h  ; VERIFY. get/set attributes, A=1 set, L=attributes, DE = name
_GETCD  equ 059h  ; VERIFY (see DI.COM, commented code). B=drive (0=current), DE=64 byte buffer
_CHDIR  equ 05Ah  ; VERIFY. DE = ASCIIZ path
_EXPLAIN  equ 066h  ; used by DI.COM. B = error code, DE = 64 byte buffer
_DOSVER equ 06Fh  ; used by DI.COM

FIBSZ equ 64    ; size of a File Info Block
MAX_DEPTH equ 24    ; maximum directory nesting (every level uses FIBSZ+ bytes of stack)
SEARCH_ATTR equ 016h  ; hidden + system + directory (files are always found)

  org 0100h

  jp  Main

HlpMes:
  db  "DELTREE v0.1 - delete a directory with all files and subdirectories",CR,LF,CR,LF
  db  "Usage:",CR,LF
  db  "DELTREE [Drive:]path [/Y]",CR,LF,CR,LF
  db  "Options:",CR,LF
  db  "  /Y  Do not ask for confirmation",CR,LF
  db  "$"
NotDos2_TXT:  db  "Only for MSX-DOS2 or Nextor!!",CR,LF,"$"
ErrArgs_TXT:  db  "Too many arguments",CR,LF,"$"
ErrLong_TXT:  db  "Path too long",CR,LF,"$"
ErrOpt_TXT: db  "Invalid option",CR,LF,"$"
ErrWild_TXT:  db  "Wildcards are not allowed",CR,LF,"$"
ErrRoot_TXT:  db  "Refusing to delete a root directory",CR,LF,"$"
ErrDot_TXT: db  "Path may not end with . or ..",CR,LF,"$"
ErrDepth_TXT: db  "Directories nested too deep",CR,LF,"$"
ErrInside_TXT:  db  "The current directory is inside the tree to delete",CR,LF,"$"
Error_TXT:  db  "*** ","$"
Ask1_TXT: db  "Delete ","$"
Ask2_TXT: db  " and everything in it? (Y/N) ","$"
Abort_TXT:  db  CR,LF,"Aborted",CR,LF,"$"
Files_TXT:  db  " files, ","$"
Dirs_TXT: db  " directories deleted",CR,LF,"$"
CRLF_TXT: db  CR,LF,"$"
all_files:  db  "*.*",0
dotdot: db  "..",0

;---------------------------------------------------
Main:
  ld  sp,stack_top
  xor a
  ld  (path_buf),a ; buffers are not part of the .COM image

  ;Check the DOS version (2 or higher)
  ld  c,_DOSVER
  call  BDOS
  or  a
  jr  nz,not_dos2
  ld  a,b
  cp  2
  jr  nc,dos2_ok
not_dos2:
  ld  de,NotDos2_TXT
  jp  Done
dos2_ok:

  call  parse_cmdline

  ld  a,(path_buf)
  or  a
  ld  de,HlpMes
  jp  z,Done      ; no path: show help

  call  validate_path

  ;remember the current drive, then select the drive of the path
  ld  c,_CURDRV
  call  BDOS
  ld  (orig_drive),a

  ld  a,(path_buf+1)
  cp  ":"
  jr  nz,drive_ok
  ld  a,(path_buf)
  and 0dfh
  sub "A"
  ld  e,a
  ld  c,_SELDSK
  call  BDOS
drive_ok:

  ;remember the current directory of that drive (with leading backslash)
  ld  b,0
  ld  de,saved_cwd+1
  ld  c,_GETCD
  call  BDOS
  or  a
  jp  nz,dos_error
  ld  a,BSLASH
  ld  (saved_cwd),a
  ld  a,1
  ld  (have_cwd),a

  ;go into the directory to delete and get its full path
  ld  de,path_buf
  ld  c,_CHDIR
  call  BDOS
  or  a
  jp  nz,dos_error

  ld  b,0
  ld  de,target_cwd
  ld  c,_GETCD
  call  BDOS
  or  a
  jp  nz,dos_error

  ld  a,(target_cwd)
  or  a
  ld  de,ErrRoot_TXT
  jp  z,Fail      ; the path resolved to the root directory

  call  cwd_inside_target
  ld  de,ErrInside_TXT
  jp  z,Fail

  ;ask for confirmation unless /Y
  ld  a,(flag_yes)
  or  a
  jr  nz,confirmed
  ld  de,Ask1_TXT
  call  print
  ld  de,path_buf
  call  print_asciiz
  ld  de,Ask2_TXT
  call  print
  ld  c,_CONIN
  call  BDOS
  and 0dfh
  cp  "Y"
  ld  de,Abort_TXT
  jp  nz,Fail
  ld  de,CRLF_TXT
  call  print
confirmed:

  ;delete everything inside
  xor a
  ld  (depth),a
  call  clear_contents

  ;back to the original directory, then remove the directory itself
  ld  de,saved_cwd
  ld  c,_CHDIR
  call  BDOS
  or  a
  jp  nz,dos_error

  ld  a,1
  ld  l,0
  ld  de,path_buf
  ld  c,_ATTR     ; clear read-only/hidden/system (errors are ignored)
  call  BDOS

  ld  de,path_buf
  ld  c,_DELETE
  call  BDOS
  or  a
  jp  nz,dos_error

  ld  hl,(dir_count)
  inc hl
  ld  (dir_count),hl

  ;report
  ld  hl,(file_count)
  call  print_num
  ld  de,Files_TXT
  call  print
  ld  hl,(dir_count)
  call  print_num
  ld  de,Dirs_TXT
  call  print

  call  cleanup
  jp  0

;---------------------------------------------------
; Print message in DE ($ terminated), restore the drive/directory and quit
Fail:
  call  print
  call  cleanup
  jp  0

; Print message in DE ($ terminated) and quit (nothing to restore yet)
Done:
  call  print
  jp  0

; A = DOS error code
dos_error:
  ld  b,a
  ld  de,error_buf
  ld  c,_EXPLAIN
  call  BDOS
  ld  de,Error_TXT
  call  print
  ld  de,error_buf
  call  print_asciiz
  ld  de,CRLF_TXT
  call  print
  call  cleanup
  jp  0

; Restore current directory (if known) and the current drive
cleanup:
  ld  a,(have_cwd)
  or  a
  jr  z,cleanup_drive
  ld  de,saved_cwd
  ld  c,_CHDIR
  call  BDOS
cleanup_drive:
  ld  a,(orig_drive)
  ld  e,a
  ld  c,_SELDSK
  call  BDOS
  ret

;---------------------------------------------------
; Parse the command line at DMA into path_buf and flag_yes.
; Errors terminate the program.
parse_cmdline:
  ld  hl,DMA
  ld  b,(hl)
  inc hl
pc_loop:
  ld  a,b
  or  a
  ret z
  ld  a,(hl)
  cp  " "
  jr  z,pc_skip
  cp  9
  jr  z,pc_skip
  cp  "/"
  jr  z,pc_opt

  ;path token
  ld  a,(path_buf)
  or  a
  ld  de,ErrArgs_TXT
  jp  nz,Done     ; a second path
  ld  de,path_buf
  ld  c,0
pc_copy:
  ld  a,(hl)
  cp  " "
  jr  z,pc_copy_done
  cp  9
  jr  z,pc_copy_done
  cp  "/"
  jr  z,pc_copy_done
  ld  a,c
  cp  63
  jr  nc,pc_toolong
  ld  a,(hl)
  ld  (de),a
  inc de
  inc c
  inc hl
  djnz  pc_copy
pc_copy_done:
  xor a
  ld  (de),a
  jr  pc_loop
pc_toolong:
  ld  de,ErrLong_TXT
  jp  Done

pc_skip:
  inc hl
  dec b
  jr  pc_loop

pc_opt:
  ld  de,ErrOpt_TXT
  inc hl
  dec b
  jp  z,Done      ; "/" without letter
  ld  a,(hl)
  and 0dfh
  cp  "Y"
  jp  nz,Done
  inc hl
  dec b
  jr  z,pc_yes
  ld  a,(hl)
  cp  " "
  jr  z,pc_yes
  cp  9
  jr  z,pc_yes
  cp  "/"
  jp  nz,Done     ; e.g. "/YES"
pc_yes:
  ld  a,1
  ld  (flag_yes),a
  jr  pc_loop

;---------------------------------------------------
; Refuse wildcards, root directories and paths ending with a dot.
; Strips one trailing backslash. Errors terminate the program.
validate_path:
  ld  hl,path_buf
vp_scan:
  ld  a,(hl)
  or  a
  jr  z,vp_end
  cp  "*"
  ld  de,ErrWild_TXT
  jp  z,Done
  cp  "?"
  jp  z,Done
  inc hl
  jr  vp_scan
vp_end:
  dec hl          ; last character (path is not empty)
  ld  a,(hl)
  cp  BSLASH
  jr  nz,vp_nostrip
  ld  (hl),0      ; strip trailing backslash, HL = new end
  jr  vp_stripped
vp_nostrip:
  inc hl          ; HL = end
vp_stripped:
  ld  de,path_buf
  ld  a,(path_buf+1)
  cp  ":"
  jr  nz,vp_nodrive
  inc de
  inc de          ; skip "X:"
vp_nodrive:
  or  a
  push  hl
  sbc hl,de       ; zero when nothing is left after the drive
  ld  a,h
  or  l
  pop hl
  ld  de,ErrRoot_TXT
  jp  z,Done
  dec hl
  ld  a,(hl)
  cp  "."
  ld  de,ErrDot_TXT
  jp  z,Done
  ret

;---------------------------------------------------
; Is saved_cwd+1 equal to, or below, target_cwd?   Z = yes
; (both come from _GETCD, no drive and no leading backslash)
cwd_inside_target:
  ld  hl,saved_cwd+1
  ld  de,target_cwd
cit_loop:
  ld  a,(de)
  or  a
  jr  z,cit_end_target
  cp  (hl)
  jr  nz,cit_no
  inc hl
  inc de
  jr  cit_loop
cit_end_target:
  ld  a,(hl)
  or  a
  ret z           ; identical
  cp  BSLASH
  ret z           ; below the target
cit_no:
  or  1           ; NZ
  ret

;---------------------------------------------------
; Delete everything in the current directory (recursive).
; Every level keeps its File Info Block on the stack.
clear_contents:
  ld  a,(depth)
  cp  MAX_DEPTH
  ld  de,ErrDepth_TXT
  jp  nc,Fail
  inc a
  ld  (depth),a

  ld  hl,-FIBSZ
  add hl,sp
  ld  sp,hl

  ld  ix,0
  add ix,sp
  ld  de,all_files
  ld  b,SEARCH_ATTR
  ld  c,_FFIRST
  call  BDOS
  jp  cc_check

cc_entry:
  ld  ix,0
  add ix,sp

  ;skip "." and ".."
  ld  a,(ix+1)
  cp  "."
  jr  nz,cc_not_dot
  ld  a,(ix+2)
  or  a
  jr  z,cc_next
  cp  "."
  jr  nz,cc_not_dot
  ld  a,(ix+3)
  or  a
  jr  z,cc_next
cc_not_dot:

  ld  a,(ix+14)
  bit 4,a
  jr  nz,cc_dir

  ;a file: clear attributes when needed, then delete
  call  cc_clear_attr
  ld  ix,0
  add ix,sp
  push  ix
  pop de
  inc de
  ld  c,_DELETE
  call  BDOS
  or  a
  jp  nz,dos_error
  ld  hl,(file_count)
  inc hl
  ld  (file_count),hl
  jr  cc_next

cc_dir:
  ;a directory: go in, empty it, come back, delete it
  push  ix
  pop de
  inc de
  ld  c,_CHDIR
  call  BDOS
  or  a
  jp  nz,dos_error

  call  clear_contents

  ld  de,dotdot
  ld  c,_CHDIR
  call  BDOS
  or  a
  jp  nz,dos_error

  call  cc_clear_attr
  ld  ix,0
  add ix,sp
  push  ix
  pop de
  inc de
  ld  c,_DELETE
  call  BDOS
  or  a
  jp  nz,dos_error
  ld  hl,(dir_count)
  inc hl
  ld  (dir_count),hl

cc_next:
  ld  ix,0
  add ix,sp
  ld  c,_FNEXT
  call  BDOS
cc_check:
  or  a
  jp  z,cc_entry  ; found an entry; any error means: no more entries

  ld  hl,FIBSZ
  add hl,sp
  ld  sp,hl
  ld  a,(depth)
  dec a
  ld  (depth),a
  ret

; Remove read-only/hidden/system from the entry in the FIB at SP+2 (return address)
cc_clear_attr:
  ld  ix,2
  add ix,sp
  ld  a,(ix+14)
  and 7
  ret z
  push  ix
  pop de
  inc de
  ld  a,1
  ld  l,0
  ld  c,_ATTR
  call  BDOS
  ret

;---------------------------------------------------
; Print $ terminated string in DE
print:
  ld  c,_STROUT
  call  BDOS
  ret

; Print ASCIIZ string in DE
print_asciiz:
  ld  a,(de)
  or  a
  ret z
  push  de
  ld  e,a
  ld  c,_CONOUT
  call  BDOS
  pop de
  inc de
  jr  print_asciiz

; Print HL as decimal number without leading zeros
print_num:
  xor a
  ld  (pn_started),a
  ld  de,-10000
  call  pn_digit
  ld  de,-1000
  call  pn_digit
  ld  de,-100
  call  pn_digit
  ld  de,-10
  call  pn_digit
  ld  a,1         ; always print the last digit
  ld  (pn_started),a
  ld  de,-1
pn_digit:
  ld  a,"0"-1
pn_loop:
  inc a
  add hl,de
  jr  c,pn_loop
  sbc hl,de
  cp  "0"
  jr  nz,pn_nonzero
  ld  c,a
  ld  a,(pn_started)
  or  a
  ret z           ; leading zero: skip
  ld  a,c
  jr  pn_out
pn_nonzero:
  ld  c,a
  ld  a,1
  ld  (pn_started),a
  ld  a,c
pn_out:
  push  hl
  ld  e,a
  ld  c,_CONOUT
  call  BDOS
  pop hl
  ret

;---------------------------------------------------
; Variables and buffers (not part of the .COM file)
file_count: dw  0
dir_count:  dw  0
flag_yes: db  0
have_cwd: db  0
orig_drive: db  0
depth:    db  0
pn_started: db  0

path_buf  equ $
saved_cwd equ path_buf+64
target_cwd  equ saved_cwd+68
error_buf equ target_cwd+68
stack_bottom  equ error_buf+68
stack_top equ stack_bottom+3072
