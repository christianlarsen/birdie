**free

dcl-ds file_t qualified template;
    field varchar(128);
    field_short char(10);
    type varchar(8);    
    length int(10);
    numeric_scale int(10);
    column_text varchar(50);
    column_heading varchar(60);
end-ds;

dcl-pr getFileInfo;
    file char(10) const;
    library char(10) const;
    fileds likeds(file_t) dim(100);   
end-pr;