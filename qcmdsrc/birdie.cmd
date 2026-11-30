             CMD        PROMPT('Generate Service Program')

             PARM       KWD(TABLE) TYPE(QTABLE) MIN(1) PROMPT('Table')
             PARM       KWD(TOLIB) TYPE(*NAME) LEN(10) DFT(*TABLELIB) +
                          SPCVAL((*TABLELIB)) +
                          PROMPT('Library for the results')
             PARM       KWD(CPYSRCF) TYPE(*NAME) LEN(10) +
                          DFT(QCPYLESRC) +
                          PROMPT('Source file for copybook')
             PARM       KWD(RPGSRCF) TYPE(*NAME) LEN(10) +
                          DFT(QRPGLESRC) +
                          PROMPT('Source file for module')
             PARM       KWD(BNDSRCF) TYPE(*NAME) LEN(10) +
                          DFT(QSRVSRC) +
                          PROMPT('Source file for binder')
             PARM       KWD(REPLACE) TYPE(*CHAR) LEN(4) RSTD(*YES) +
                          DFT(*NO) VALUES(*NO *YES) +
                          PROMPT('Replace if generated before')
             PARM       KWD(CREATE) TYPE(*CHAR) LEN(4) RSTD(*YES) +
                          DFT(*YES) VALUES(*YES *NO) +
                          PROMPT('Create service program')

 QTABLE:     QUAL       TYPE(*NAME) LEN(10) MIN(1)
             QUAL       TYPE(*NAME) LEN(10) MIN(1) PROMPT('Library')
