**free
// Templates
dcl-ds FILE_t qualified template;
    field_short varchar(10);
    field varchar(128);
    type varchar(8);    
    length int(10);
    numeric_scale int(10);
    column_text varchar(50);
    column_heading varchar(60);
    isidentity char(3); 
    isprimary ind;
end-ds;

dcl-s LINE_t varchar(200) template;

dcl-ds LINES_t qualified template;
    line like(LINE_t);
end-ds;

dcl-s ERROR_t ind template;

dcl-s MESSAGE_t varchar(256) template;

// Constants
dcl-c CNST_SPC ' ';
dcl-c CNST_TAB '   ';
dcl-c CNST_DCL_DS 'dcl-ds';
dcl-c CNST_DCL_S 'dcl-s';
dcl-c CNST_END_DS 'end-ds';
dcl-c CNST_LIKEDS 'likeds(';
dcl-c CNST_LIKE 'like(';
dcl-c CNST_LIKE_ERROR_T 'like(error_t)';
dcl-c CNST_CONST 'const';
dcl-c CNST_QUALIFIED 'qualified';
dcl-c CNST_TEMPLATE 'template';
dcl-c CNST_CHAR 'char(';
dcl-c CNST_CHAR_1 'char(1)';
dcl-c CNST_VARCHAR 'varchar(';
dcl-c CNST_IND 'ind';
dcl-c CNST_ZONED 'zoned(';
dcl-c CNST_DCL_PR 'dcl-pr';
dcl-c CNST_END_PR 'end-pr';
dcl-c CNST_DCL_PI 'dcl-pi';
dcl-c CNST_END_PI 'end-pi';
dcl-c CNST_DCL_PROC 'dcl-proc';
dcl-c CNST_END_PROC 'end-proc';
dcl-c CNST_ADD '_Add';
dcl-c CNST_REMOVE '_Remove';
dcl-c CNST_RETRIEVE '_Retrieve';
dcl-c CNST_EXPORT 'export';

//
// BIRDIE_createSrcSRVPGM : Create sources for service program
//
dcl-pr BIRDIE_createSrcSRVPGM like(error_t);
    library char(10) const;
    file char(10) const;
    createSRVPGM char(1) const;
    replace char(4) const;
    msg like(MESSAGE_t);
    qcpyspf char(10) const options(*nopass);
    qrpglespf char(10) const options(*nopass);
    qsrvspf char(10) const options(*nopass);
    fileDS likeds(file_t) dim(100) options(*varsize:*nopass);
    numberFields zoned(3) options(*nopass);
end-pr;
