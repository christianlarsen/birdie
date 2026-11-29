**free
ctl-opt nomain;

/include "qcpylesrc/birdie_h.rpgle"

// 
// BIRDIE_getFileInfo : Retrieves information from library/file indicated into fileDS structure.
//
dcl-proc BIRDIE_getFileInfo;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        fileDS likeds(FILE_t) dim(100) options(*varsize);
        numfields zoned(3);
    end-pi;
    dcl-s error like(ERROR_t);
    dcl-s file_p like(file);
    dcl-s library_p like(library);
    dcl-s constraint varchar(50);
    dcl-s constraint_type varchar(50);
    dcl-s field char(128);
    dcl-s z zoned(3);
    dcl-s firstid zoned(3);
    dcl-s lastid zoned(3);

    monitor;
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
                        coalesce(column_heading, ' '),
                        coalesce(is_identity,' ')
                from qsys2.syscolumns
                where system_table_name = :file_p and
                      system_table_schema = :library_p;
        exec sql
            open c1;

        exec sql
            fetch c1 for 100 rows into :fileDS;

        if sqlcod <> 0 and sqlcod <> 326;
            error = *on;
            return error;
        endif;

        exec sql
            get diagnostics 
                :numfields = ROW_COUNT;

        exec sql
            close c1;
    on-error;
        error = *on;
        return error;
    endmon;

    // If table has no fields, error.
    if numfields <= 0;
        error = *on;
        return error;
    endif;

    // Controls first and last field with "is identity"
    // By the moment, only first X fields, all together.
    firstid = 0;
    lastid = 0;
    for z = 1 to numfields;
        if fileDS(z).isidentity = 'YES';
            if firstid = 0;
                firstid = z;
            endif;
            if lastid = 0;
                lastid = z;
            else;
                if lastid = z - 1;
                    lastid = z;
                else;
                    error = *on;
                    return error;
                endif;
            endif;
        endif;
        if firstid > 1;
           error = *on;
           return error;
        endif;
    endfor;
    if lastid = numfields;
        error = *on;
        return error;
    endif;

    // Looks for the primary keys
    for z = 1 to numfields;
        field = fileDS(z).field;
        constraint = *blanks;
        exec sql
            select constraint_name into :constraint
            from qsys2.syskeycst
            where system_table_name = :file_p and
                  system_table_schema = :library_p and
                  column_name = :field;
        if sqlcod <> 0 and sqlcod <> 100;
            error = *on;
            return error;
        endif;
        if constraint <> *blanks;
            constraint_type = *blanks;
            exec sql
                select constraint_type into :constraint_type
                from qsys2.syscst
                where system_table_name = :file_p and
                    system_table_schema = :library_p and
                    constraint_name = :constraint;
            if sqlcod <> 0 and sqlcod <> 100;
                error = *on;
                return error;
            endif;
            if constraint_type = 'PRIMARY KEY';
                fileDS(z).isprimary = *on;
            endif;
        endif;
    endfor;
    
    return error;
        
end-proc;

// 
// BIRDIE_createErrorTemplate : Creates template for the ERROR_t type.
//
dcl-proc BIRDIE_createErrorTemplate;
    dcl-pi *n like(ERROR_t);
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s error like(ERROR_t);

    monitor;
        numlines = 0;
        linesDS(1).line = CNST_DCL_S + CNST_SPC + 'ERROR_t' + CNST_SPC + CNST_IND + ';';
        linesDS(2).line = *blanks;
        numlines = 2;
    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createTemplate : Creates template for the structure of the file in fileDS.
//
dcl-proc BIRDIE_createTemplate;
    dcl-pi *n like(ERROR_t);
        name varchar(50) const;
        fileDS likeds(FILE_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s line zoned(5);
    dcl-s error like(ERROR_t);

    monitor;
        // Initialize number of lines written
        numlines = 0;
        
        numlines += 1;
        linesDS(1).line = CNST_DCL_DS + CNST_SPC + %trim(%upper(name)) +'_t ' + CNST_QUALIFIED + CNST_SPC + CNST_TEMPLATE + ';';
        
        for line = 1 to numfields;

            // If the field IS_IDENTITY, cannot be included in the structure
            if fileDS(line).isidentity = 'YES';
                iter;
            endif;
            
            // Name of the field
            numlines += 1;
            if fileDS(line).field <> *blanks;
                linesDS(numlines).line = CNST_TAB + %trim(%lower(fileDS(line).field));
            else;
                linesDS(numlines).line = CNST_TAB + %trim(%lower(fileDS(line).field_short));
            endif;

            // Type
            select;
            when fileDS(line).type = 'CHAR';
                linesDS(numlines).line += CNST_SPC + CNST_CHAR;
            when fileDS(line).type = 'VARCHAR';
                linesDS(numlines).line += CNST_SPC + CNST_VARCHAR;
            when fileDS(line).type = 'NUMERIC';
                linesDS(numlines).line += CNST_SPC + CNST_ZONED;
            // ??????
            endsl;
            
            // Length
            linesDS(numlines).line += %trim(%editc(fileDS(line).length:'Z'));
            if fileDS(line).numeric_scale = 0;
                linesDS(numlines).line += ');';
            else;
                linesDS(numlines).line += ':' + %trim(%editc(fileDS(line).numeric_scale:'Z')) + ');';
            endif;       
            // If primary key, indicates
            if fileDS(line).isprimary;
                linesDS(numlines).line += CNST_SPC + CNST_SPC + '// Primary key';
            endif; 
        endfor;

        numlines += 1;
        linesDS(numlines).line = CNST_END_DS + ';';
        numlines += 1;
        linesDS(numlines).line = *blanks;
    on-error;
        error = *on;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_addLine : Adds line to linesDS
//
dcl-proc BIRDIE_addLine;
    dcl-pi *n;
        line like(LINE_t) const;
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    numlines += 1;
    linesDS(numlines).line = line;
end-proc;

// 
// BIRDIE_createFunctionAdd : Creates procedure that adds record to the file
//
dcl-proc BIRDIE_createFunctionAdd;
    dcl-pi *n like(ERROR_t);
        name varchar(50) const;
        type char(1) const;
        fileDS likeds(FILE_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s a zoned(5);
    dcl-s z zoned(5);
    dcl-s line like(LINE_t);
    dcl-s error like(ERROR_t);

    monitor;

        numlines = 0;

        select;
        // Prototype
        when type = 'P';
            // Line 1
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 2
            line = CNST_DCL_PR + CNST_SPC + %trim(%upper(name)) + CNST_ADD + CNST_SPC + CNST_LIKE_ERROR_T + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 3
            line = CNST_TAB + 'struct' + CNST_SPC + CNST_LIKEDS + %trim(%upper(name)) + '_t) ' + CNST_CONST + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 4
            BIRDIE_addLine(CNST_END_PR + ';':linesDS:numlines);

        // Procedure
        when type = 'R';
            // Line 1
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 2
            line = CNST_DCL_PROC + CNST_SPC + %trim(%upper(name)) + CNST_ADD + CNST_SPC + CNST_EXPORT + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 3
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 4
            line = CNST_TAB + CNST_DCL_PI + ' *n ' + CNST_LIKE + 'error_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 5
            line = CNST_TAB + CNST_TAB + 'struct' + CNST_SPC + CNST_LIKEDS + %trim(%lower(name)) + '_t) ' + CNST_CONST + ';';        
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 6
            line = CNST_TAB + CNST_END_PI + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 7
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 8
            line = CNST_TAB + CNST_DCL_S + ' error ' + CNST_LIKE + 'error_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 9
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 10
            line = CNST_TAB + 'exec sql';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 11
            line = CNST_TAB + CNST_TAB + 'insert into ' + name;
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 12
            line = CNST_TAB + CNST_TAB + CNST_TAB + 'values ( '; 
            // If there are any "identify" fields, I must leave them out of the 
            // structure
            for z = 1 to numfields;
                if fileDS(z).isidentity = 'YES';
                    line += 'default, ';
                endif;
            endfor;
            line += ':struct );';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 13
            BIRDIE_addLine(*blanks:linesDS:numlines);      
            // Line 14
            line = CNST_TAB + 'if sqlcod <> 0;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 15
            line = CNST_TAB + CNST_TAB + 'error = *on;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 16
            line = CNST_TAB + CNST_TAB + 'return error;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 17
            line = CNST_TAB + 'endif;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 18
            BIRDIE_addLine(*blanks:linesDS:numlines);      
            // Line 19
            line = CNST_TAB + 'return error;';
            BIRDIE_addLine(line:linesDS:numlines);        
            // Line 20
            BIRDIE_addLine(*blanks:linesDS:numlines);        
            // Line 21
            line = CNST_END_PROC + ';';
            BIRDIE_addLine(line:linesDS:numlines);
        endsl;
    on-error;
        error = *on;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createFunctionRemove : Creates procedure that removes a record from the file
//
dcl-proc BIRDIE_createFunctionRemove;
    dcl-pi *n like(ERROR_t);
        name varchar(50) const;
        type char(1) const;
        fileDS likeds(FILE_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s a zoned(5);
    dcl-s line like(LINE_t);
    dcl-s error like(ERROR_t);
    dcl-s numprimary zoned(5);

    monitor;

        numlines = 0;

        select;
        // Prototype
        when type = 'P';
            // Line 1
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 2
            line = CNST_DCL_PR + CNST_SPC + %trim(%upper(name)) + CNST_REMOVE + CNST_SPC + CNST_LIKE_ERROR_T + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 3(s) for different fields (primary keys)
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                iter;
                endif;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif;
                line += CNST_SPC;
                // Type
                select;
                when fileDS(a).type = 'CHAR';
                    line += CNST_CHAR;
                when fileDS(a).type = 'VARCHAR';
                    line += CNST_VARCHAR;
                when fileDS(a).type = 'NUMERIC';
                    line += CNST_ZONED;
                // ??????
                endsl;
                // Length
                line += %trim(%editc(fileDS(a).length:'Z'));
                if fileDS(a).numeric_scale = 0;
                    line += ') const;';
                else;
                    line += ':' + %trim(%editc(fileDS(a).numeric_scale:'Z')) + ') const;';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            // Line 4
            BIRDIE_addLine(CNST_END_PR + ';':linesDS:numlines);

        // Procedure
        when type = 'R';
            // Let's count how many primary keys we have
            numprimary = 0;
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                    iter;
                endif;
                numprimary += 1;
            endfor;
            // Line 1
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 2
            line = CNST_DCL_PROC + CNST_SPC + %trim(%upper(name)) + CNST_REMOVE + CNST_SPC + CNST_EXPORT + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 3
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 4
            line = CNST_TAB + CNST_DCL_PI + ' *n ' + CNST_LIKE + 'error_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 5(s) for different fields (primary keys)
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                iter;
                endif;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif;
                line += CNST_SPC;
                // Type
                select;
                when fileDS(a).type = 'CHAR';
                    line += CNST_CHAR;
                when fileDS(a).type = 'VARCHAR';
                    line += CNST_VARCHAR;
                when fileDS(a).type = 'NUMERIC';
                    line += CNST_ZONED;
                // ??????
                endsl;

                // Length
                line += %trim(%editc(fileDS(a).length:'Z'));
                if fileDS(a).numeric_scale = 0;
                    line += ') const;';
                else;
                    line += ':' + %trim(%editc(fileDS(a).numeric_scale:'Z')) + ') const;';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            // Line 6
            line = CNST_TAB + CNST_END_PI + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 7
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 8
            line = CNST_TAB + CNST_DCL_S + ' error ' + CNST_LIKE + 'error_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 9
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 10
            line = CNST_TAB + 'exec sql';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 11
            line = CNST_TAB + CNST_TAB + 'delete' + CNST_SPC + %trim(name) + CNST_SPC + 'where';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 12(s)
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                iter;
                endif;
                numprimary -= 1;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif;
                line += CNST_SPC + '= :';
                if fileDS(a).field <> *blanks;
                    line += %trim(%lower(fileDS(a).field));
                else;
                    line += %trim(%lower(fileDS(a).field_short));
                endif;
                if numprimary > 0;
                    line += ' and';
                else;
                    line += ';';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            // Line 14
            BIRDIE_addLine(*blanks:linesDS:numlines);      
            // Line 15
            line = CNST_TAB + 'if sqlcod <> 0;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 16
            line = CNST_TAB + CNST_TAB + 'error = *on;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 17
            line = CNST_TAB + CNST_TAB + 'return error;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 18
            line = CNST_TAB + 'endif;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 19
            BIRDIE_addLine(*blanks:linesDS:numlines);      
            // Line 20
            line = CNST_TAB + 'return error;';
            BIRDIE_addLine(line:linesDS:numlines);        
            // Line 21
            BIRDIE_addLine(*blanks:linesDS:numlines);        
            // Line 22
            line = CNST_END_PROC + ';';
            BIRDIE_addLine(line:linesDS:numlines);
        endsl;
    on-error;
        error = *on;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createFunctionRetrieve : Creates procedure that retrieves a record from the file
//
dcl-proc BIRDIE_createFunctionRetrieve;
    dcl-pi *n like(ERROR_t);
        name varchar(50) const;
        type char(1) const;
        fileDS likeds(FILE_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s a zoned(5);
    dcl-s line like(LINE_t);
    dcl-s error like(ERROR_t);
    dcl-s numprimary zoned(5);

    monitor;

        numlines = 0;

        select;
        // Prototype
        when type = 'P';
            // Line 1
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 2
            line = CNST_DCL_PR + CNST_SPC + %trim(%upper(name)) + CNST_RETRIEVE + CNST_SPC + CNST_LIKE_ERROR_T + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 3(s) for different fields (primary keys)
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                    iter;
                endif;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif;
                line += CNST_SPC;
                // Type
                select;
                when fileDS(a).type = 'CHAR';
                    line += CNST_CHAR;
                when fileDS(a).type = 'VARCHAR';
                    line += CNST_VARCHAR;
                when fileDS(a).type = 'NUMERIC';
                    line += CNST_ZONED;
                // ??????
                endsl;
                // Length
                line += %trim(%editc(fileDS(a).length:'Z'));
                if fileDS(a).numeric_scale = 0;
                    line += ') const;';
                else;
                    line += ':' + %trim(%editc(fileDS(a).numeric_scale:'Z')) + ') const;';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            // Line 4
            line = CNST_TAB + 'struct' + CNST_SPC + CNST_LIKEDS + %trim(%lower(name)) + '_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 5
            BIRDIE_addLine(CNST_END_PR + ';':linesDS:numlines);

        // Procedure
        when type = 'R';
            // Let's count how many primary keys we have
            numprimary = 0;
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                    iter;
                endif;
                numprimary += 1;
            endfor;
            // Line 1
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 2
            line = CNST_DCL_PROC + CNST_SPC + %trim(%upper(name)) + CNST_RETRIEVE + CNST_SPC + CNST_EXPORT + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 3
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 4
            line = CNST_TAB + CNST_DCL_PI + ' *n ' + CNST_LIKE + 'error_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 5(s) for different fields (primary keys)
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                iter;
                endif;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif;
                line += CNST_SPC;
                // Type
                select;
                when fileDS(a).type = 'CHAR';
                    line += CNST_CHAR;
                when fileDS(a).type = 'VARCHAR';
                    line += CNST_VARCHAR;
                when fileDS(a).type = 'NUMERIC';
                    line += CNST_ZONED;
                // ??????
                endsl;
                // Length
                line += %trim(%editc(fileDS(a).length:'Z'));
                if fileDS(a).numeric_scale = 0;
                    line += ') const;';
                else;
                    line += ':' + %trim(%editc(fileDS(a).numeric_scale:'Z')) + ') const;';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            // Line 6
            line = CNST_TAB + CNST_TAB + 'struct' + CNST_SPC + CNST_LIKEDS + %trim(%lower(name)) + '_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 7
            line = CNST_TAB + CNST_END_PI + ';';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 8
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 9
            line = CNST_TAB + CNST_DCL_S + ' error ' + CNST_LIKE + 'error_t);';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 10
            BIRDIE_addLine(*blanks:linesDS:numlines);
            // Line 11
            line = CNST_TAB + 'exec sql';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 12(s)
            line = CNST_TAB + CNST_TAB + 'select';
            BIRDIE_addLine(line:linesDS:numlines);
            for a = 1 to numfields;
                if fileDS(a).isidentity = 'YES';
                    iter;
                endif;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif; 
                if a < numfields;
                    line = %trim(line) + ',';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            line = CNST_TAB + CNST_TAB + CNST_TAB + 'into :struct';
            BIRDIE_addLine(line:linesDS:numlines);
            line = CNST_TAB + CNST_TAB + CNST_TAB + 'from ' + %trim(name) + ' where';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 13(s)
            for a = 1 to numfields;
                if not fileDS(a).isprimary;
                iter;
                endif;
                numprimary -= 1;
                if fileDS(a).field <> *blanks;
                    line = CNST_TAB + CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field));
                else;
                    line = CNST_TAB + CNST_TAB + CNST_TAB + %trim(%lower(fileDS(a).field_short));
                endif;
                line += CNST_SPC + '= :';
                if fileDS(a).field <> *blanks;
                    line += %trim(%lower(fileDS(a).field));
                else;
                    line += %trim(%lower(fileDS(a).field_short));
                endif;
                if numprimary > 0;
                    line += ' and';
                else;
                    line += ';';
                endif;
                BIRDIE_addLine(line:linesDS:numlines);
            endfor;
            // Line 14
            BIRDIE_addLine(*blanks:linesDS:numlines);      
            // Line 15
            line = CNST_TAB + 'if sqlcod <> 0;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 16
            line = CNST_TAB + CNST_TAB + 'error = *on;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 17
            line = CNST_TAB + CNST_TAB + 'return error;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 18
            line = CNST_TAB + 'endif;';
            BIRDIE_addLine(line:linesDS:numlines);
            // Line 19
            BIRDIE_addLine(*blanks:linesDS:numlines);      
            // Line 20
            line = CNST_TAB + 'return error;';
            BIRDIE_addLine(line:linesDS:numlines);        
            // Line 21
            BIRDIE_addLine(*blanks:linesDS:numlines);        
            // Line 22
            line = CNST_END_PROC + ';';
            BIRDIE_addLine(line:linesDS:numlines);
        endsl;
    on-error;
        error = *on;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createFunction : Creates function/procedure
//
dcl-proc BIRDIE_createFunction;
    dcl-pi *n like(ERROR_t);
        code zoned(2) const;
        type char(1) const;
        name varchar(50) const;
        fileDS likeds(FILE_t) dim(100) options(*varsize);
        numfields zoned(3);
        linesDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s error like(ERROR_t);

    select;
    // 1=Add record to file
    when code = 1;        
        error = BIRDIE_createFunctionAdd(name:type:fileDS:numfields:linesDS:numlines);
    // 2=Removes record from file
    when code = 2;        
        error = BIRDIE_createFunctionRemove(name:type:fileDS:numfields:linesDS:numlines);
    // 3=Retrieves record from file
    when code = 3;        
        error = BIRDIE_createFunctionRetrieve(name:type:fileDS:numfields:linesDS:numlines);
    endsl;

    return error;

end-proc;

// 
// BIRDIE_createSRCPFmember : Creates member for source physical file (if doesnt exists)
//
dcl-proc BIRDIE_createSRCPFmember;
    dcl-pi *n like(ERROR_t);
        file char(21) const;
        member char(10) const;
        text char(50) const;
        type char(10) const;
    end-pi;
    dcl-s error like(ERROR_t);
    dcl-s cmd varchar(100);

    monitor;
        cmd = 'ADDPFM FILE(' + %trim(file) + ') MBR(' + %trim(member) + ') TEXT(''' +
        %trim(text) + ''') +
        SRCTYPE(' + %trim(type) + ')';

        exec sql
           call qsys2.qcmdexc(:cmd);
    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_createALIAStomember : Creates alias to member for source physical file 
// (first it removes it if exists)
//
dcl-proc BIRDIE_createALIAStomember;
    dcl-pi *n like(ERROR_t);
        file char(21) const;
        member char(10) const;
    end-pi;
    dcl-s stm1 varchar(100);
    dcl-s error like(ERROR_t);

    monitor;

        exec sql
            DROP ALIAS QTEMP.SRCBIRDIE;

        stm1 = 'CREATE ALIAS QTEMP.SRCBIRDIE FOR ' + %trim(file) + '(' +
            %trim(member) + ')';

        exec sql
            prepare salias from :stm1;
    
        exec sql
            execute salias;
    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_removesALIAStomember : Removes alias to member for source physical file 
//
dcl-proc BIRDIE_removesALIAStomember;
    dcl-pi *n like(ERROR_t);
    end-pi;
    dcl-s error like(ERROR_t);

    monitor;
        exec sql
            DROP ALIAS QTEMP.SRCBIRDIE;
    on-error;
        error = *on;
        return error;
    endmon;

    return error;
end-proc;

// 
// BIRDIE_insertIntoTempFile : Insert lines into temp file
//
dcl-proc BIRDIE_insertIntoTempFile;
    dcl-pi *n like(ERROR_t);
        lineDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;

    dcl-s statement varchar(100);
    dcl-s z int(10);
    dcl-s error like(ERROR_t);
    dcl-s linetoadd like(LINE_t);

    monitor;
        statement = 'INSERT INTO QTEMP.SRCBIRDIE VALUES ( ?, 0, ? )';

        exec sql
            prepare sinsert from :statement;

        for z = 1 to numlines;
            linetoadd = lineDS(z).line;

            exec sql
                execute sinsert using :z , :linetoadd;

        endfor;
    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_addLinestoSource : Add lines to indicated source
//
dcl-proc BIRDIE_addLinestoSource;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const options(*omit);
        lineDS likeds(LINES_t) dim(1000) options(*varsize);
        numlines zoned(5);
    end-pi;
    dcl-s file char(21);
    dcl-s filedot char(21);
    dcl-s num1 int(10);
    dcl-s cmd varchar(100);
    dcl-s stm2 varchar(100);
    dcl-s line1 varchar(200);
    dcl-s text_p char(50);
    dcl-s error like(ERROR_t);

    // Trying to create the source member
    file = %trim(library) + '/' + %trim(srcpf);
    filedot = %trim(library) + '.' + %trim(srcpf);

    if %omitted(text);
        text_p = *blanks;
    else;
        text_p = text;
    endif;

    error = BIRDIE_createSRCPFmember(file:member:text_p:type);
    if error;
        return error;
    endif;

    error = BIRDIE_createALIAStomember(filedot:member);
    if error;
        return error;
    endif;

    error = BIRDIE_insertIntoTempFile(lineDS:numlines);
    if error;
        return error;
    endif;

    error = BIRDIE_removesALIAStomember();
    if error;
        return error;
    endif;

    return error;

end-proc;

// 
// BIRDIE_addFirstLinesPrototype : Add first lines to prototype source
//
dcl-proc BIRDIE_addFirstLinesPrototype;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const;
    end-pi;
    dcl-s error like(ERROR_t);
    dcl-s file char(21);
    dcl-s filedot char(21);
    dcl-s num2 int(10);
    dcl-s cmd varchar(100);
    dcl-s stm3 varchar(100);
    dcl-s line2 like(LINES_t);
    dcl-ds linesDS likeds(LINES_t) dim(*auto:100);
    dcl-s numlines zoned(5);

    monitor;
        %elem(linesDS) = 0;

        linesDS(1).line = '**free';
        numlines = 1;

        // Trying to create the source member
        file = %trim(library) + '/' + %trim(srcpf);
        filedot = %trim(library) + '.' + %trim(srcpf);

        error = BIRDIE_createSRCPFmember(file:member:text:type);
        if error;
            return error;
        endif;

        error = BIRDIE_createALIAStomember(filedot:member);
        if error;
            return error;
        endif;

        error = BIRDIE_insertIntoTempFile(linesDS:numlines);
        if error;
            return error;
        endif;

        error = BIRDIE_removesALIAStomember();
        if error;
            return error;
        endif;

    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_addFirstLinesProcedure : Add first lines to procedure source
//
dcl-proc BIRDIE_addFirstLinesProcedure;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        type char(10) const;
        text char(50) const;
        qcpyspf char(10) const options(*nopass);
    end-pi;
    dcl-s error like(ERROR_t);
    dcl-s file char(21);
    dcl-s filedot char(21);
    dcl-s num3 int(10);
    dcl-s cmd varchar(100);
    dcl-s line3 like(LINE_t);
    dcl-s qcpyspfp like(qcpyspf);
    dcl-ds linesDS likeds(LINES_t) dim(*auto:100);
    dcl-s numlines zoned(5);

    monitor;
        if %parms > 5;
            qcpyspfp = %lower(qcpyspf);
        else;
            qcpyspfp = 'qcpylesrc';
        endif;

        %elem(linesDS) = 0;

        linesDS(1).line = '**free';
        linesDS(2).line = 'ctl-opt nomain;';
        linesDS(3).line = *blanks;
        linesDS(4).line = '/copy ' + %trim(qcpyspfp) + ',' + %trim(member) + '_h';
        linesDS(5).line = *blanks;
        numlines = 5;

        // Trying to create the source member
        file = %trim(library) + '/' + %trim(srcpf);
        filedot = %trim(library) + '.' + %trim(srcpf);

        error = BIRDIE_createSRCPFmember(file:member:text:type);
        if error;
            return error;
        endif;

        error = BIRDIE_createALIAStomember(filedot:member);
        if error;
            return error;
        endif;

        error = BIRDIE_insertIntoTempFile(linesDS:numlines);
        if error;
            return error;
        endif;

        error = BIRDIE_removesALIAStomember();
        if error;
            return error;
        endif;

    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_checkMember : Checks that the source file exists, and if the member exists in it.
//
dcl-proc BIRDIE_checkMember;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        exists ind;
        msg like(MESSAGE_t);
    end-pi;
    dcl-s chklib char(10);
    dcl-s chkfile char(10);
    dcl-s chkmbr char(10);
    dcl-s chkcount int(10);
    dcl-s error like(ERROR_t);

    chklib = %upper(library);
    chkfile = %upper(srcpf);
    chkmbr = %upper(member);
    exists = *off;

    exec sql
        select count(*) into :chkcount
        from qsys2.systables
        where system_table_schema = :chklib and
              system_table_name = :chkfile and
              file_type = 'S';
    if sqlcod <> 0;
        msg = 'Error checking source file ' + %trim(chklib) + '/' + %trim(chkfile) +
            '. SQLCODE ' + %char(sqlcod) + '.';
        error = *on;
        return error;
    endif;
    if chkcount = 0;
        msg = 'Source file ' + %trim(chklib) + '/' + %trim(chkfile) + ' not found.';
        error = *on;
        return error;
    endif;

    exec sql
        select count(*) into :chkcount
        from qsys2.syspartitionstat
        where system_table_schema = :chklib and
              system_table_name = :chkfile and
              system_table_member = :chkmbr;
    if sqlcod <> 0;
        msg = 'Error checking member ' + %trim(chkfile) + '(' + %trim(chkmbr) +
            '). SQLCODE ' + %char(sqlcod) + '.';
        error = *on;
        return error;
    endif;
    exists = (chkcount > 0);

    return error;

end-proc;

// 
// BIRDIE_clearMember : Clears the source member, to generate it again.
//
dcl-proc BIRDIE_clearMember;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        msg like(MESSAGE_t);
    end-pi;
    dcl-s clrcmd varchar(100);
    dcl-s error like(ERROR_t);

    clrcmd = 'CLRPFM FILE(' + %trim(library) + '/' + %trim(srcpf) +
        ') MBR(' + %trim(member) + ')';
    exec sql
        call qsys2.qcmdexc(:clrcmd);
    if sqlcod < 0;
        msg = 'Error clearing member ' + %trim(srcpf) + '(' + %trim(member) +
            '). Is it in use? See the joblog.';
        error = *on;
    endif;

    return error;

end-proc;

// 
// BIRDIE_prepareMembers : Checks the three source members before writing anything.
// If any of them exists, they are cleared only when replace is *YES.
//
dcl-proc BIRDIE_prepareMembers;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        fileh char(10) const;
        qcpyspf char(10) const;
        qrpglespf char(10) const;
        qsrvspf char(10) const;
        replace char(4) const;
        msg like(MESSAGE_t);
    end-pi;
    dcl-s srcpfs char(10) dim(3);
    dcl-s members char(10) dim(3);
    dcl-s found ind dim(3);
    dcl-s list varchar(100);
    dcl-s z int(10);
    dcl-s error like(ERROR_t);

    srcpfs(1) = qcpyspf;
    members(1) = fileh;
    srcpfs(2) = qrpglespf;
    members(2) = file;
    srcpfs(3) = qsrvspf;
    members(3) = file;

    // Checks everything before changing anything
    for z = 1 to 3;
        error = BIRDIE_checkMember(library:srcpfs(z):members(z):found(z):msg);
        if error;
            return error;
        endif;
        if found(z);
            list += ' ' + %trim(srcpfs(z)) + '(' + %trim(members(z)) + ')';
        endif;
    endfor;

    if list <> '' and replace <> '*YES';
        msg = 'Already exists:' + list + '. Use replace *YES to overwrite.';
        error = *on;
        return error;
    endif;

    for z = 1 to 3;
        if found(z);
            error = BIRDIE_clearMember(library:srcpfs(z):members(z):msg);
            if error;
                return error;
            endif;
        endif;
    endfor;

    return error;

end-proc;

// 
// BIRDIE_createSrcSRVPGM : Creates sources and object of a SRVPGM giving a file.
//
dcl-proc BIRDIE_createSrcSRVPGM export;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        createSRVPGM char(1) const;
        replace char(4) const;
        msg like(MESSAGE_t);
        qcpyspf char(10) const options(*nopass);
        qrpglespf char(10) const options(*nopass);
        qsrvspf char(10) const options(*nopass);
        fileDS_parm likeds(file_t) dim(100) options(*varsize:*nopass);
        numberFields_parm zoned(3) options(*nopass);
    end-pi;
    // QCMDEXC - Executes CMD
    dcl-pr QCMDEXC extpgm('QCMDEXC');
        *n char(320);
        *n packed(15:5);
    end-pr;
    dcl-s command char(320);
    dcl-s length packed(15:5);

    dcl-s numfields zoned(3);
    dcl-s linestemplate zoned(5);
    dcl-s linesproto zoned(5);
    dcl-s linesprocedure zoned(5);
    dcl-s linesfunctions zoned(5);
    dcl-s name char(10);
    dcl-s fileh char(10);
    dcl-s error like(ERROR_t);
    dcl-s z zoned(5);
    dcl-s qcpyspfp char(10);
    dcl-s qrpglespfp char(10);
    dcl-s qsrvspfp char(10);
    dcl-ds fileDS likeds(FILE_t) dim(*auto:100);
    dcl-ds templateDS likeds(LINES_t) dim(*auto:100);
    dcl-ds protoDS likeds(LINES_t) dim(*auto:100);
    dcl-ds procedureDS likeds(LINES_t) dim(*auto:100);
    dcl-ds functionDS likeds(LINES_t) dim(*auto:100);

    msg = 'Unexpected error. See the joblog.';

    monitor;
        // Controls number of parameters
        select;
        when %parms = 8 or %parms = 10;
            qcpyspfp = qcpyspf;
            qrpglespfp = qrpglespf;
            qsrvspfp = qsrvspf;
        when %parms = 5;
            qcpyspfp = 'QCPYLESRC';
            qrpglespfp = 'QRPGLESRC';
            qsrvspfp = 'QSRVSRC';
        other;
            msg = 'Wrong number of parameters.';
            error = *on;
            return error;
        endsl;

        if replace <> '*YES' and replace <> '*NO';
            msg = 'Replace must be *YES or *NO.';
            error = *on;
            return error;
        endif;

        // Name of table must be 8 characters length or less
        name = %lower(file);
        if %len(%trim(file)) > 8;
            msg = 'The table name is longer than 8 characters.';
            error = *on;
            return error;
        endif;
        fileh = %trim(file) + '_H';

        // Retrieves information of the fields of the physical file
        %elem(fileDS) = 0;
        numfields = 0;
        error = BIRDIE_getFileInfo(library:file:fileDS:numfields);
        if error;
            msg = 'Error reading the definition of table ' + %trim(library) + '/' +
                %trim(file) + '.';
            return error;
        endif;
        %elem(fileDS:*keep) = numfields;

        // Checks for primary key in the file
        error = *on;
        for z = 1 to numfields;
            if fileDS(z).isprimary;
                error = *off;
                leave;
            endif;
        endfor;
        if error;
            msg = 'Table ' + %trim(library) + '/' + %trim(file) + ' has no primary key.';
            return error;
        endif;

        // Checks source files and members before writing anything
        error = BIRDIE_prepareMembers(library:file:fileh:qcpyspfp:qrpglespfp:qsrvspfp:replace:msg);
        if error;
            return error;
        endif;

        msg = 'Error generating the sources. See the joblog.';

        // Creates prototypes
        // Adds first lines to prototype source
        error = BIRDIE_addFirstLinesPrototype(library:qcpyspfp:fileh:'RPGLE':'Headers for ' + %upper(file));
        if error;
            return error;
        endif;

        // Adds templates
        // - Creates template for data type (structure of the file)
        %elem(templateDS) = 0;
        linestemplate = 0;
        error = BIRDIE_createTemplate(name:fileDS:numfields:templateDS:linestemplate);
        if error;
            return error;
        endif;
        %elem(templateDS:*keep) = linestemplate;
        error = BIRDIE_addLinestoSource(library:qcpyspfp:fileh:'RPGLE':*omit:templateDS:linestemplate);
        if error;
            return error;
        endif;

        // - Creates template for error_t
        %elem(templateDS) = 0;
        linestemplate = 0;
        error = BIRDIE_createErrorTemplate(templateDS:linestemplate);
        if error;
            return error;
        endif;
        %elem(templateDS:*keep) = linestemplate;
        error = BIRDIE_addLinestoSource(library:qcpyspfp:fileh:'RPGLE':*omit:templateDS:linestemplate);
        if error;
            return error;
        endif;

        // Adds prototypes to QCPYLESRC (or the SRCPF indicated in PARMS)
        // number "1" (add), "P" (prototype) into protoDS
        %elem(protoDS) = 0;
        linesproto = 0;
        error = BIRDIE_createFunction(1:'P':name:fileDS:numfields:protoDS:linesproto);
        if error;
            return error;
        endif;
        %elem(protoDS:*keep) = linesproto;    
        error = BIRDIE_addLinestoSource(library:qcpyspfp:fileh:'RPGLE':*omit:protoDS:linesproto);
        if error;
            return error;
        endif;

        // number "2" (remove), "P" (prototype) into protoDS
        %elem(protoDS) = 0;
        linesproto = 0;
        error = BIRDIE_createFunction(2:'P':name:fileDS:numfields:protoDS:linesproto);
        if error;
            return error;
        endif;
        %elem(protoDS:*keep) = linesproto;    
        error = BIRDIE_addLinestoSource(library:qcpyspfp:fileh:'RPGLE':*omit:protoDS:linesproto);
        if error;
            return error;
        endif;

        // number "3" (retrieve), "P" (prototype) into protoDS
        %elem(protoDS) = 0;
        linesproto = 0;
        error = BIRDIE_createFunction(3:'P':name:fileDS:numfields:protoDS:linesproto);
        if error;
            return error;
        endif;
        %elem(protoDS:*keep) = linesproto;    
        error = BIRDIE_addLinestoSource(library:qcpyspfp:fileh:'RPGLE':*omit:protoDS:linesproto);
        if error;
            return error;
        endif;

        // Creates procedures:
        // Adds first lines to procedures source
        error = BIRDIE_addFirstLinesProcedure(library:qrpglespfp:file:'SQLRPGLE':'Procedures for ' + %upper(file):qcpyspfp);
        if error;
            return error;
        endif;

        // Adds procedures to QRPGLESRC (or the SRCPF indicated in PARMS)
        // number "1" (add), "R" (procedure) into procedureDS
        %elem(procedureDS) = 0;
        linesprocedure = 0; 
        error = BIRDIE_createFunction(1:'R':name:fileDS:numfields:procedureDS:linesprocedure);
        if error;
            return error;
        endif;
        %elem(procedureDS:*keep) = linesprocedure; 
        error = BIRDIE_addLinestoSource(library:qrpglespfp:file:'SQLRPGLE':*omit:procedureDS:linesprocedure);
        if error;
            return error;
        endif;

        // number "2" (remove), "R" (procedure) into procedureDS
        %elem(procedureDS) = 0;
        linesprocedure = 0; 
        error = BIRDIE_createFunction(2:'R':name:fileDS:numfields:procedureDS:linesprocedure);
        if error;
            return error;
        endif;
        %elem(procedureDS:*keep) = linesprocedure; 
        error = BIRDIE_addLinestoSource(library:qrpglespfp:file:'SQLRPGLE':*omit:procedureDS:linesprocedure);
        if error;
            return error;
        endif;

        // number "3" (retrieve), "R" (procedure) into procedureDS
        %elem(procedureDS) = 0;
        linesprocedure = 0; 
        error = BIRDIE_createFunction(3:'R':name:fileDS:numfields:procedureDS:linesprocedure);
        if error;
            return error;
        endif;
        %elem(procedureDS:*keep) = linesprocedure; 
        error = BIRDIE_addLinestoSource(library:qrpglespfp:file:'SQLRPGLE':*omit:procedureDS:linesprocedure);
        if error;
            return error;
        endif;

        // Creates bind source:
        // Adds lines for the different exported functions
        %elem(functionDS) = 0;
        functionDS(1).line = 'strpgmexp signature(''' + %trim(%upper(file)) + ''') pgmlvl(*current)';
        functionDS(2).line = 'export symbol(' + %trim(%upper(name)) + '_Add)';
        functionDS(3).line = 'export symbol(' + %trim(%upper(name)) + '_Remove)';
        functionDS(4).line = 'export symbol(' + %trim(%upper(name)) + '_Retrieve)';
        functionDS(5).line = 'endpgmexp';
        linesfunctions = 5;
        error = BIRDIE_addLinestoSource(library:qsrvspfp:file:'BND':*omit:functionDS:linesfunctions);
        if error;
            return error;
        endif;
        
        // If indicated, the program creates automatically the SRVPGM
        if createSRVPGM = 'Y';
            msg = 'Sources written, but the compilation failed. See the joblog.';
        
            // Executes 
            // CRTSQLRPGI ...
            command = 'CRTSQLRPGI OBJ(*CURLIB/' + 
               %trim(%upper(file)) + ') SRCFILE(*LIBL/' +
               %trim(%upper(qrpglespfp)) + ') SRCMBR(' +
               %trim(%upper(file)) + ') COMMIT(*NONE) OBJTYPE(*MODULE) RPGPPOPT(*LVL2) DBGVIEW(*SOURCE)';
            length = %len(%trim(command));
            QCMDEXC(command:length);

            // Executes
            // CRTSRVPGM ...
            command = 'CRTSRVPGM SRVPGM(*CURLIB/' +
                %trim(%upper(file)) + ') MODULE(*LIBL/' +
                %trim(%upper(file)) + ') EXPORT(*SRCFILE) SRCFILE(*LIBL/' +
                %trim(%upper(qsrvspfp)) + ') SRCMBR( ' +
                %trim(%upper(file)) + ')';
            length = %len(%trim(command));
            QCMDEXC(command:length);

            // Removes module
            command = 'DLTMOD MODULE(*LIBL/' + 
                %trim(%upper(file)) + ')';
            length = %len(%trim(command));
            QCMDEXC(command:length);

        endif;

        if %parms = 10;
            fileDS_parm = fileDS;
            numberFields_parm = numfields;
        endif;

        msg = '';

    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;
