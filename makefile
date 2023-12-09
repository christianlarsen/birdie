
BIN_LIB=CLV1
LIBLIST=$(BIN_LIB) CLV1
SHELL=/QOpenSys/usr/bin/qsh

all: birdie01.rpgle birdie.mod.sqlrpgle 

%.mod.sqlrpgle:
	system -s "CHGATR OBJ('/home/CLV/birdie/qrpglesrc/$*.mod.sqlrpgle') ATR(*CCSID) VALUE(1252)"
	liblist -a $(LIBLIST);\
	system "CRTSQLRPGI OBJ($(BIN_LIB)/$*) SRCSTMF('/home/CLV/birdie/qrpglesrc/$*.mod.sqlrpgle') COMMIT(*NONE) DBGVIEW(*SOURCE) OPTION(*EVENTF) OBJTYPE(*MODULE) RPGPPOPT(*LVL2)"
	system "CRTSRVPGM SRVPGM($(BIN_LIB)/$*) MODULE($(BIN_LIB)/$*) EXPORT(*SRCFILE) SRCSTMF('/home/CLV/birdie/qsrvsrc/$*.bnd')"
	system "DLTMOD MODULE($(BIN_LIB)/$*)"

%.rpgle:
	system -s "CHGATR OBJ('/home/CLV/birdie/qrpglesrc/$*.rpgle') ATR(*CCSID) VALUE(1252)"
	liblist -a $(LIBLIST);\
	system "CRTBNDRPG PGM($(BIN_LIB)/$*) SRCSTMF('/home/CLV/birdie/qrpglesrc/$*.rpgle') DBGVIEW(*SOURCE) OPTION(*EVENTF)"
