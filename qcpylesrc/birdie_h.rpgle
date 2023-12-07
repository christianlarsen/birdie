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

// 
// BIRDIE_getFileInfo : Retrieves information from library/file indicated into fileDS structure.
//
dcl-pr BIRDIE_getFileInfo;
    file char(10) const;
    library char(10) const;
    fileds likeds(file_t) dim(100);   
    numfields zoned(3);
end-pr;