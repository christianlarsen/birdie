**free

// Templates
dcl-ds file_t qualified template;
    field_short varchar(10);
    field varchar(128);
    type varchar(8);    
    length int(10);
    numeric_scale int(10);
    column_text varchar(50);
    column_heading varchar(60);
end-ds;

dcl-s line_t varchar(200) template;

dcl-ds lines_t qualified template;
    line like(line_t);
end-ds;

dcl-s error_t char(1) template;

// Constants
dcl-c CNST_DCL_DS 'dcl-ds';
dcl-c CNST_END_DS 'end-ds';
dcl-c CNST_LIKEDS 'likeds(';
dcl-c CNST_CONST 'const';
dcl-c CNST_QUALIFIED 'qualified';
dcl-c CNST_TEMPLATE 'template';
dcl-c CNST_CHAR ' char(';
dcl-c CNST_CHAR_1 'char(1)';
dcl-c CNST_ZONED ' zoned(';
dcl-c CNST_DCL_PR 'dcl-pr';
dcl-c CNST_END_PR 'end-pr';
dcl-c CNST_DCL_PI 'dcl-pi';
dcl-c CNST_END_PI 'end-pi';
dcl-c CNST_DCL_PROC 'dcl-proc';
dcl-c CNST_END_PROC 'end-proc';
dcl-c CNST_ADD '_Add';
dcl-c CNST_EXPORT 'export';

// 
// BIRDIE_getFileInfo : Retrieves information from library/file indicated into fileDS structure.
//
dcl-pr BIRDIE_getFileInfo like(error_t);
    file char(10) const;
    library char(10) const;
    fileds likeds(file_t) dim(100) options(*varsize); 
    numfields zoned(3);
end-pr;

// 
// BIRDIE_createTemplate : Creates template for the structure of the file in fileDS.
//
dcl-pr BIRDIE_createTemplate like(error_t);
    name varchar(50) const;
    fileds likeds(file_t) dim(100) options(*varsize); 
    numfields zoned(3);
    lineDS likeds(lines_t) dim(1000) options(*varsize);
    numlines zoned(5);
end-pr;

// 
// BIRDIE_createFunction : Creates function/procedure 
//
dcl-pr BIRDIE_createFunction like(error_t);
    code zoned(2) const;
    type char(1) const;
    name varchar(50) const;
    fileds likeds(file_t) dim(100) options(*varsize); 
    numfields zoned(3);
    lineDS likeds(lines_t) dim(1000) options(*varsize);
    numlines zoned(5);
end-pr;

// 
// BIRDIE_addLinestoSource : Add lines to indicated source
//
dcl-pr BIRDIE_addLinestoSource like(error_t);
    library char(10) const;
    srcpf char(10) const;
    member char(10) const;
    type char(10) const;
    text char(50) const options(*omit);
    lineDS likeds(lines_t) dim(1000) options(*varsize);
    numlines zoned(5);
end-pr;

//
// BIRDIE_createSrcSRVPGM : Create sources for service program
//
dcl-pr BIRDIE_createSrcSRVPGM like(error_t);
    library char(10) const;
    file char(10) const;
end-pr;


