# Birdie
#
#   gmake BIN_LIB=MYLIB
#
# Run it from the root of the project (or use gmake -C <path>).
# All the paths are relative to the root of the project.

SHELL=/QOpenSys/usr/bin/qsh

ifeq ($(strip $(BIN_LIB)),)
$(error BIN_LIB is required. Example: gmake BIN_LIB=MYLIB)
endif

.PHONY: all ccsid modules program command test

all: command

# Source files must have a CCSID that the compilers can read
ccsid:
	system -s "CHGATR OBJ('qcmdsrc/birdie.cmd') ATR(*CCSID) VALUE(1252)"
	system -s "CHGATR OBJ('qcpylesrc/birdie_h.rpgle') ATR(*CCSID) VALUE(1252)"
	system -s "CHGATR OBJ('qrpglesrc/birdie.rpgle') ATR(*CCSID) VALUE(1252)"
	system -s "CHGATR OBJ('qrpglesrc/birdie.mod.sqlrpgle') ATR(*CCSID) VALUE(1252)"

modules: ccsid
	system "CRTSQLRPGI OBJ($(BIN_LIB)/BIRDIEMOD) SRCSTMF('qrpglesrc/birdie.mod.sqlrpgle') COMMIT(*NONE) DBGVIEW(*SOURCE) OPTION(*EVENTF) OBJTYPE(*MODULE) RPGPPOPT(*LVL2)"
	system "CRTRPGMOD MODULE($(BIN_LIB)/BIRDIEPGM) SRCSTMF('qrpglesrc/birdie.rpgle') DBGVIEW(*SOURCE) OPTION(*EVENTF)"

program: modules
	system "CRTPGM PGM($(BIN_LIB)/BIRDIE) MODULE($(BIN_LIB)/BIRDIEPGM $(BIN_LIB)/BIRDIEMOD) ENTMOD(*FIRST) ACTGRP(*NEW)"
	system "DLTMOD MODULE($(BIN_LIB)/BIRDIEPGM)"
	system "DLTMOD MODULE($(BIN_LIB)/BIRDIEMOD)"

command: program
	system "CRTCMD CMD($(BIN_LIB)/BIRDIE) PGM($(BIN_LIB)/BIRDIE) SRCSTMF('qcmdsrc/birdie.cmd') TEXT('Generate service program')"

# Tests: gmake test BIN_LIB=MYLIB TEST_LIB=BIRDTEST
# Everything in TEST_LIB is deleted: use a library only for the tests.
test: command
	/QOpenSys/usr/bin/qsh tests/run.sh "$(BIN_LIB)" "$(TEST_LIB)"
