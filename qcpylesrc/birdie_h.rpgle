**free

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
    text char(50) const;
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
