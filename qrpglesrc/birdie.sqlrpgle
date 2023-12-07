**free
ctl-opt nomain;

/include "/home/CLV/birdie/qcpylesrc/birdie_h.rpgle"

// 
// BIRDIE_getFileInfo : Retrieves information from library/file indicated into fileDS structure.
//
dcl-proc BIRDIE_getFileInfo export;
    dcl-pi *n;
        library char(10) const;
        file char(10) const;
        fileDS likeds(file_t) dim(100);
        numfields zoned(3);
    end-pi;

    dcl-s maxRows zoned(5);
    dcl-s file_p like(file);
    dcl-s library_p like(library);

    library_p = %upper(library);
    file_p = %upper(file);
    clear fileDS;
    numfields = 0;

    exec sql
        declare c1 cursor for
            select  system_column_name , 
                    column_name , 
                    data_type, length, 
                    coalesce(numeric_scale, 0),
                    coalesce(column_text,' '),
                    coalesce(column_heading, ' ')
            from qsys2.syscolumns
            where system_table_name = :file_p and
                  system_table_schema = :library_p;
    exec sql
        open c1;

    maxRows = 100;
    exec sql
        fetch c1 for :maxRows rows into :fileDS;

    exec sql
        get diagnostics 
            :numfields = row_count;

    exec sql
        close c1;
        
end-proc;

