**free
ctl-opt nomain;

/include "qcpylesrc/birdie_h.rpgle"

// 
// BIRDIE_getFileInfo : Retrieves and validates the columns of the table.
//
dcl-proc BIRDIE_getFileInfo;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        table likeds(TABLE_t);
        msg like(MESSAGE_t);
    end-pi;
    dcl-s inflib char(10);
    dcl-s inffile char(10);
    dcl-s infname varchar(128);
    dcl-s infsysname char(10);
    dcl-s inftype varchar(8);
    dcl-s inflength int(10);
    dcl-s infscale int(10);
    dcl-s infprec int(10);
    dcl-s infnull char(1);
    dcl-s infident varchar(3);
    dcl-s infprimary char(1);
    dcl-s infkeypos int(10);
    dcl-s numkeys int(10);
    dcl-s numrecord int(10);
    dcl-s z int(10);
    dcl-s error like(ERROR_t);

    clear table;
    inflib = %upper(library);
    inffile = %upper(file);

    exec sql
        declare c1 cursor for
            select c.column_name,
                   c.system_column_name,
                   c.data_type,
                   c.length,
                   coalesce(c.numeric_scale, 0),
                   coalesce(c.datetime_precision, 0),
                   c.is_nullable,
                   coalesce(c.is_identity, 'NO'),
                   case when p.column_name is null then '0' else '1' end,
                   coalesce(p.keypos, 0)
            from qsys2.syscolumns c
            left join (
                select k.column_name, k.ordinal_position as keypos
                from qsys2.syscst s
                join qsys2.syskeycst k
                  on k.constraint_schema = s.constraint_schema and
                     k.constraint_name = s.constraint_name
                where s.system_table_schema = :inflib and
                      s.system_table_name = :inffile and
                      s.constraint_type = 'PRIMARY KEY'
            ) p on p.column_name = c.column_name
            where c.system_table_schema = :inflib and
                  c.system_table_name = :inffile and
                  (c.hidden = 'N' or p.column_name is not null)
            order by c.ordinal_position;

    exec sql
        open c1;

    dow sqlcod >= 0 and not error;
        exec sql
            fetch c1 into :infname, :infsysname, :inftype, :inflength, :infscale,
                          :infprec, :infnull, :infident, :infprimary, :infkeypos;
        if sqlcod <> 0;
            leave;
        endif;

        if table.count = MAX_COLUMNS;
            msg = 'The table has more than ' + %char(MAX_COLUMNS) + ' columns.';
            error = *on;
            leave;
        endif;

        table.count += 1;
        table.column(table.count).name = %lower(infname);
        table.column(table.count).sysname = %trim(%lower(infsysname));
        table.column(table.count).isidentity = (infident = 'YES');
        table.column(table.count).isprimary = (infprimary = '1');
        table.column(table.count).keypos = infkeypos;
        table.column(table.count).isnullable = (infnull = 'Y');

        if infprimary = '1';
            numkeys += 1;
        endif;
        if infident <> 'YES';
            numrecord += 1;
        endif;

        table.column(table.count).type =
            BIRDIE_getType(inftype:inflength:infscale:infprec);

        select;
        when table.column(table.count).type = '';
            msg = 'Column ' + infname + ': type ' + inftype + ' is not supported.';
            if %scan('INT':inftype) > 0;
                msg = 'Column ' + infname + ': binary with decimals is not supported.';
            endif;
            error = *on;
        when %check(CNST_NAMECHARS:infname) > 0 or
             %scan(%subst(infname:1:1):'0123456789_') > 0;
            msg = 'Column ' + infname + ': the name is not valid in RPG.';
            error = *on;
        endsl;
    enddo;

    if not error and sqlcod < 0;
        msg = 'Error reading table ' + %trim(inflib) + '/' + %trim(inffile) +
            '. SQLCODE ' + %char(sqlcod) + '.';
        error = *on;
    endif;

    exec sql
        close c1;

    if error;
        return error;
    endif;

    select;
    when table.count = 0;
        msg = 'Table ' + %trim(inflib) + '/' + %trim(inffile) + ' not found.';
        error = *on;
    when numrecord = 0;
        msg = 'Table ' + %trim(inflib) + '/' + %trim(inffile) + ' only has identity columns.';
        error = *on;
    endsl;

    // Without primary key (DDS), it can be used the unique key of the file
    if not error and numkeys = 0;
        error = BIRDIE_getUniqueKey(library:file:table:msg);
    endif;

    if not error;
        for z = 1 to table.count;
            // A condition like column = NULL never finds the record
            if table.column(z).isprimary and table.column(z).isnullable;
                msg = 'Column ' + %upper(table.column(z).name) +
                    ' is part of the key and allows NULL, which is not supported.';
                error = *on;
                leave;
            endif;
            // Names used in the generated procedures
            if (table.column(z).isprimary or table.column(z).isidentity) and
               (table.column(z).name = 'record' or
                (BIRDIE_hasNulls(table) and
                 (table.column(z).name = 'nulls' or table.column(z).name = 'sqlnulls')));
                msg = 'Column ' + %upper(table.column(z).name) +
                    ': the name is not allowed in the key or identity.';
                error = *on;
                leave;
            endif;
        endfor;
    endif;

    return error;

end-proc;

// 
// BIRDIE_getUniqueKey : Marks the columns of the unique key of a physical file (DDS).
// If there is no unique key, or it cannot be used, it returns an error.
//
dcl-proc BIRDIE_getUniqueKey;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        table likeds(TABLE_t);
        msg like(MESSAGE_t);
    end-pi;
    dcl-s keylib char(10);
    dcl-s keyfile char(10);
    dcl-s keynames varchar(2000);
    dcl-s keyunique varchar(30);
    dcl-s keyderived varchar(3);
    dcl-s keysparse varchar(3);
    dcl-s keycount int(10);
    dcl-s fullname varchar(22);
    dcl-s token varchar(2000);
    dcl-s pos int(10);
    dcl-s found int(10);
    dcl-s z int(10);
    dcl-s error like(ERROR_t);

    keylib = %upper(library);
    keyfile = %upper(file);
    fullname = %trim(keylib) + '/' + %trim(keyfile);

    // All the members have the same key
    exec sql
        select coalesce(cast(column_names as varchar(2000)), ''),
               coalesce("UNIQUE", ''),
               coalesce(derived_key, 'NO'),
               coalesce(sparse, 'NO'),
               coalesce(number_key_columns, 0)
        into :keynames, :keyunique, :keyderived, :keysparse, :keycount
        from qsys2.syspartitionindexes
        where system_table_schema = :keylib and
              system_table_name = :keyfile and
              index_type = 'PHYSICAL'
        fetch first 1 row only;

    select;
    when sqlcod = 100;
        msg = 'Table ' + fullname + ' has no primary key or unique key.';
        error = *on;
    when sqlcod < 0;
        msg = 'Error reading the key of ' + fullname + '. SQLCODE ' + %char(sqlcod) + '.';
        error = *on;
    when %trim(keyunique) <> 'UNIQUE';
        msg = 'The key of ' + fullname + ' is not unique.';
        error = *on;
    when %trim(keyderived) = 'YES' or %trim(keysparse) = 'YES';
        msg = 'The key of ' + fullname + ' is derived or sparse, which is not supported.';
        error = *on;
    endsl;
    if error;
        return error;
    endif;

    // Names are separated by commas. There could be something after the name (DESC...)
    dow keynames <> '';
        pos = %scan(',':keynames);
        if pos > 0;
            token = %trim(%subst(keynames:1:pos - 1));
            keynames = %trim(%subst(keynames:pos + 1));
        else;
            token = %trim(keynames);
            keynames = '';
        endif;
        pos = %scan(' ':token);
        if pos > 1;
            token = %subst(token:1:pos - 1);
        endif;
        token = %lower(token);

        for z = 1 to table.count;
            if token = table.column(z).name or token = table.column(z).sysname;
                if not table.column(z).isprimary;
                    table.column(z).isprimary = *on;
                    found += 1;
                    table.column(z).keypos = found;
                endif;
                leave;
            endif;
        endfor;
    enddo;

    // All the columns of the key must have been found
    if found = 0 or found <> keycount;
        msg = 'The columns of the key of ' + fullname + ' could not be determined.';
        error = *on;
    endif;

    return error;

end-proc;

// 
// BIRDIE_getType : Returns the RPG type of a column ('' if not supported).
//
dcl-proc BIRDIE_getType;
    dcl-pi *n varchar(30);
        type varchar(8) const;
        length int(10) const;
        scale int(10) const;
        precision int(10) const;
    end-pi;
    dcl-s size varchar(20);

    size = '(' + %char(length) + ')';
    if scale > 0;
        size = '(' + %char(length) + ':' + %char(scale) + ')';
    endif;

    select;
    when type = 'CHAR';
        return 'char(' + %char(length) + ')';
    when type = 'VARCHAR';
        return 'varchar(' + %char(length) + ')';
    when type = 'NUMERIC';
        return 'zoned' + size;
    when type = 'DECIMAL';
        return 'packed' + size;
    // Binary fields with decimals (DDS): an integer would lose them
    when %scan('INT':type) > 0 and scale > 0;
        return '';
    when type = 'SMALLINT';
        return 'int(5)';
    when type = 'INTEGER';
        return 'int(10)';
    when type = 'BIGINT';
        return 'int(20)';
    when type = 'DATE';
        return 'date';
    when type = 'TIME';
        return 'time';
    when type = 'TIMESTMP';
        return 'timestamp(' + %char(precision) + ')';
    endsl;

    return '';

end-proc;

// 
// BIRDIE_addLine : Adds a line to the source, with the indicated indentation level.
//
dcl-proc BIRDIE_addLine;
    dcl-pi *n;
        src likeds(SOURCE_t);
        level int(10) const;
        text like(LINE_t) const;
    end-pi;
    dcl-s line like(LINE_t);
    dcl-s z int(10);

    for z = 1 to level;
        line += CNST_TAB;
    endfor;
    line += text;

    src.count += 1;
    src.line(src.count) = line;

end-proc;

// 
// BIRDIE_addHeading : Adds the heading of a procedure to the source.
//
dcl-proc BIRDIE_addHeading;
    dcl-pi *n;
        src likeds(SOURCE_t);
        text like(LINE_t) const;
    end-pi;

    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:CNST_RULE);
    BIRDIE_addLine(src:0:'// ' + text);
    BIRDIE_addLine(src:0:CNST_RULE);

end-proc;

// 
// BIRDIE_addColumns : Adds the definition of the columns to the source.
// keys = *on  : columns of the primary key, as parameters.
// keys = *off : columns of the record (identity columns are not included).
//
dcl-proc BIRDIE_addColumns;
    dcl-pi *n;
        src likeds(SOURCE_t);
        level int(10) const;
        table likeds(TABLE_t);
        keys ind const;
    end-pi;
    dcl-s list int(10) dim(MAX_COLUMNS);
    dcl-s count int(10);
    dcl-s padded char(140);
    dcl-s name varchar(140);
    dcl-s text like(LINE_t);
    dcl-s width int(10);
    dcl-s i int(10);
    dcl-s z int(10);

    count = BIRDIE_getColumns(table:keys:list);

    // Names are aligned
    for i = 1 to count;
        name = BIRDIE_getDefName(table.column(list(i)).name:keys);
        if %len(name) > width;
            width = %len(name);
        endif;
    endfor;

    for i = 1 to count;
        z = list(i);
        padded = BIRDIE_getDefName(table.column(z).name:keys);
        text = %subst(padded:1:width) + ' ' + table.column(z).type;
        if keys;
            text += ' const;';
        else;
            text += ';';
            if table.column(z).isprimary;
                text += '  // Key';
            endif;
        endif;
        BIRDIE_addLine(src:level:text);
    endfor;

end-proc;

// 
// BIRDIE_getColumns : Returns the positions of the columns of the key (keys = *on), in
// the order of the key, or of the record (keys = *off), in the order of the table.
//
dcl-proc BIRDIE_getColumns;
    dcl-pi *n int(10);
        table likeds(TABLE_t);
        keys ind const;
        list int(10) dim(MAX_COLUMNS);
    end-pi;
    dcl-s count int(10);
    dcl-s k int(10);
    dcl-s z int(10);

    if not keys;
        for z = 1 to table.count;
            if BIRDIE_isIncluded(table.column(z):*off);
                count += 1;
                list(count) = z;
            endif;
        endfor;
        return count;
    endif;

    for k = 1 to table.count;
        for z = 1 to table.count;
            if table.column(z).isprimary and table.column(z).keypos = k;
                count += 1;
                list(count) = z;
                leave;
            endif;
        endfor;
    endfor;

    return count;

end-proc;

// 
// BIRDIE_isKeyInOrder : Indicates if the columns of the key are in the same order
// in the key as in the table.
//
dcl-proc BIRDIE_isKeyInOrder;
    dcl-pi *n ind;
        table likeds(TABLE_t);
    end-pi;
    dcl-s last int(10);
    dcl-s z int(10);

    for z = 1 to table.count;
        if table.column(z).isprimary;
            if table.column(z).keypos < last;
                return *off;
            endif;
            last = table.column(z).keypos;
        endif;
    endfor;

    return *on;

end-proc;

// 
// BIRDIE_isIncluded : Indicates if the column belongs to the key or to the record.
//
dcl-proc BIRDIE_isIncluded;
    dcl-pi *n ind;
        column likeds(COLUMN_t) const;
        keys ind const;
    end-pi;

    if keys;
        return column.isprimary;
    endif;

    return (not column.isidentity);

end-proc;

// 
// BIRDIE_getDefName : Returns the name for a definition. If it is the same as
// an operation code, RPG needs dcl-parm or dcl-subf before it.
//
dcl-proc BIRDIE_getDefName;
    dcl-pi *n varchar(140);
        name varchar(128) const;
        keys ind const;
    end-pi;

    if %scan(' ' + name + ' ':CNST_OPCODES) > 0;
        if keys;
            return 'dcl-parm ' + name;
        endif;
        return 'dcl-subf ' + name;
    endif;

    return name;

end-proc;

// 
// BIRDIE_addList : Adds the list of the columns of the record to the source.
//
dcl-proc BIRDIE_addList;
    dcl-pi *n;
        src likeds(SOURCE_t);
        first varchar(20) const;
        last varchar(20) const;
        table likeds(TABLE_t);
    end-pi;
    dcl-s prefix varchar(20);
    dcl-s blanks char(20);
    dcl-s lastcol int(10);
    dcl-s z int(10);

    for z = 1 to table.count;
        if BIRDIE_isIncluded(table.column(z):*off);
            lastcol = z;
        endif;
    endfor;

    prefix = first;
    for z = 1 to lastcol;
        if not BIRDIE_isIncluded(table.column(z):*off);
            iter;
        endif;
        if z < lastcol;
            BIRDIE_addLine(src:2:prefix + table.column(z).name + ',');
        else;
            BIRDIE_addLine(src:2:prefix + table.column(z).name + last);
        endif;
        prefix = %subst(blanks:1:%len(first));
    endfor;

end-proc;

// 
// BIRDIE_addWhere : Adds the where clause (primary key) to the source.
//
dcl-proc BIRDIE_addWhere;
    dcl-pi *n;
        src likeds(SOURCE_t);
        table likeds(TABLE_t);
    end-pi;
    dcl-s list int(10) dim(MAX_COLUMNS);
    dcl-s count int(10);
    dcl-s prefix varchar(20);
    dcl-s suffix varchar(1);
    dcl-s i int(10);
    dcl-s z int(10);

    count = BIRDIE_getColumns(table:*on:list);

    prefix = ' where ';
    for i = 1 to count;
        z = list(i);
        if i = count;
            suffix = ';';
        endif;
        BIRDIE_addLine(src:2:prefix + table.column(z).name + ' = :' +
            table.column(z).name + suffix);
        prefix = '   and ';
    endfor;

end-proc;

// 
// BIRDIE_addSet : Adds the set clause of the update to the source.
//
dcl-proc BIRDIE_addSet;
    dcl-pi *n;
        src likeds(SOURCE_t);
        table likeds(TABLE_t);
    end-pi;
    dcl-s prefix varchar(20);
    dcl-s suffix varchar(1);
    dcl-s lastcol int(10);
    dcl-s z int(10);

    for z = 1 to table.count;
        if BIRDIE_isUpdatable(table.column(z));
            lastcol = z;
        endif;
    endfor;

    prefix = '   set ';
    suffix = ',';
    for z = 1 to lastcol;
        if not BIRDIE_isUpdatable(table.column(z));
            iter;
        endif;
        if z = lastcol;
            suffix = '';
        endif;
        BIRDIE_addLine(src:2:prefix + table.column(z).name + ' = ' +
            BIRDIE_getHost(table.column(z)) + suffix);
        prefix = '       ';
    endfor;

end-proc;

// 
// BIRDIE_isUpdatable : Indicates if the column can be updated (key and identity cannot).
//
dcl-proc BIRDIE_isUpdatable;
    dcl-pi *n ind;
        column likeds(COLUMN_t) const;
    end-pi;

    return (not column.isprimary and not column.isidentity);

end-proc;

// 
// BIRDIE_hasUpdate : Indicates if the table has any column that can be updated.
//
dcl-proc BIRDIE_hasUpdate;
    dcl-pi *n ind;
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    for z = 1 to table.count;
        if BIRDIE_isUpdatable(table.column(z));
            return *on;
        endif;
    endfor;

    return *off;

end-proc;

// 
// BIRDIE_getIdentity : Returns the position of the identity column (0 if there is none).
//
dcl-proc BIRDIE_getIdentity;
    dcl-pi *n int(10);
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    for z = 1 to table.count;
        if table.column(z).isidentity;
            return z;
        endif;
    endfor;

    return 0;

end-proc;

// 
// BIRDIE_addCheck : Adds the control of errors after an SQL statement to the source.
//
dcl-proc BIRDIE_addCheck;
    dcl-pi *n;
        src likeds(SOURCE_t);
        upper varchar(10) const;
    end-pi;

    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:1:'if sqlcode < 0 or sqlcode = ' + upper + '_NOTFOUND;');
    BIRDIE_addLine(src:2:'return sqlcode;');
    BIRDIE_addLine(src:1:'endif;');
    BIRDIE_addLine(src:0:'');

end-proc;

// 
// BIRDIE_hasNulls : Indicates if the table has any column that allows NULL.
//
dcl-proc BIRDIE_hasNulls;
    dcl-pi *n ind;
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    for z = 1 to table.count;
        if table.column(z).isnullable;
            return *on;
        endif;
    endfor;

    return *off;

end-proc;

// 
// BIRDIE_getHost : Returns the host variable of the column, with its indicator if needed.
//
dcl-proc BIRDIE_getHost;
    dcl-pi *n varchar(300);
        column likeds(COLUMN_t) const;
    end-pi;

    if column.isnullable;
        return ':record.' + column.name + ' :sqlnulls.' + column.name;
    endif;

    return ':record.' + column.name;

end-proc;

// 
// BIRDIE_addHostList : Adds the list of the host variables of the record to the source.
//
dcl-proc BIRDIE_addHostList;
    dcl-pi *n;
        src likeds(SOURCE_t);
        first varchar(20) const;
        last varchar(20) const;
        table likeds(TABLE_t);
    end-pi;
    dcl-s prefix varchar(20);
    dcl-s blanks char(20);
    dcl-s lastcol int(10);
    dcl-s z int(10);

    for z = 1 to table.count;
        if BIRDIE_isIncluded(table.column(z):*off);
            lastcol = z;
        endif;
    endfor;

    prefix = first;
    for z = 1 to lastcol;
        if not BIRDIE_isIncluded(table.column(z):*off);
            iter;
        endif;
        if z < lastcol;
            BIRDIE_addLine(src:2:prefix + BIRDIE_getHost(table.column(z)) + ',');
        else;
            BIRDIE_addLine(src:2:prefix + BIRDIE_getHost(table.column(z)) + last);
        endif;
        prefix = %subst(blanks:1:%len(first));
    endfor;

end-proc;

// 
// BIRDIE_addNulls : Adds the definition of the indicators of NULL to the source.
//
dcl-proc BIRDIE_addNulls;
    dcl-pi *n;
        src likeds(SOURCE_t);
        level int(10) const;
        table likeds(TABLE_t);
        type varchar(30) const;
    end-pi;
    dcl-s padded char(140);
    dcl-s name varchar(140);
    dcl-s width int(10);
    dcl-s z int(10);

    // Names are aligned
    for z = 1 to table.count;
        if table.column(z).isnullable;
            name = BIRDIE_getDefName(table.column(z).name:*off);
            if %len(name) > width;
                width = %len(name);
            endif;
        endif;
    endfor;

    for z = 1 to table.count;
        if table.column(z).isnullable;
            padded = BIRDIE_getDefName(table.column(z).name:*off);
            BIRDIE_addLine(src:level:%subst(padded:1:width) + ' ' + type + ';');
        endif;
    endfor;

end-proc;

// 
// BIRDIE_addBeforeSql : Adds what is needed before the SQL statement, when there are
// columns that allow NULL.
//
dcl-proc BIRDIE_addBeforeSql;
    dcl-pi *n;
        src likeds(SOURCE_t);
        action varchar(10) const;
        upper varchar(10) const;
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    if action = CNST_REMOVE or not BIRDIE_hasNulls(table);
        return;
    endif;

    BIRDIE_addLine(src:1:'dcl-ds sqlnulls qualified inz;');
    BIRDIE_addNulls(src:2:table:'int(5)');
    BIRDIE_addLine(src:1:'end-ds;');
    BIRDIE_addLine(src:0:'');

    if action = CNST_RETRIEVE;
        // SQL does not change the variable when the column is NULL
        // Only those columns: the key received could be a field of the same record
        for z = 1 to table.count;
            if table.column(z).isnullable;
                BIRDIE_addLine(src:1:'clear record.' + table.column(z).name + ';');
            endif;
        endfor;
        BIRDIE_addLine(src:1:'clear nulls;');
    else;
        for z = 1 to table.count;
            if table.column(z).isnullable;
                BIRDIE_addLine(src:1:'sqlnulls.' + table.column(z).name + ' = ' +
                    upper + '_sqlNull(nulls.' + table.column(z).name + ');');
            endif;
        endfor;
    endif;
    BIRDIE_addLine(src:0:'');

end-proc;

// 
// BIRDIE_addAfterSelect : Adds the treatment of the indicators after retrieving.
//
dcl-proc BIRDIE_addAfterSelect;
    dcl-pi *n;
        src likeds(SOURCE_t);
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    BIRDIE_addLine(src:1:'// Data that could not be converted is an error, not a NULL');
    for z = 1 to table.count;
        if table.column(z).isnullable;
            BIRDIE_addLine(src:1:'if sqlnulls.' + table.column(z).name + ' < -1;');
            BIRDIE_addLine(src:2:'return -802;');
            BIRDIE_addLine(src:1:'endif;');
        endif;
    endfor;
    BIRDIE_addLine(src:0:'');

    for z = 1 to table.count;
        if table.column(z).isnullable;
            BIRDIE_addLine(src:1:'nulls.' + table.column(z).name + ' = (sqlnulls.' +
                table.column(z).name + ' = -1);');
        endif;
    endfor;
    BIRDIE_addLine(src:0:'');

end-proc;

// 
// BIRDIE_addSqlNull : Adds the procedure that converts an indicator to the one of SQL.
//
dcl-proc BIRDIE_addSqlNull;
    dcl-pi *n;
        src likeds(SOURCE_t);
        upper varchar(10) const;
    end-pi;

    BIRDIE_addHeading(src:upper + '_sqlNull : Returns the SQL indicator (-1 = NULL)');
    BIRDIE_addLine(src:0:'dcl-proc ' + upper + '_sqlNull;');
    BIRDIE_addLine(src:1:'dcl-pi *n int(5);');
    BIRDIE_addLine(src:2:'isnull ind const;');
    BIRDIE_addLine(src:1:'end-pi;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:1:'if isnull;');
    BIRDIE_addLine(src:2:'return -1;');
    BIRDIE_addLine(src:1:'endif;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:1:'return 0;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'end-proc;');

end-proc;

// 
// BIRDIE_addParameters : Adds the parameters of a generated procedure to the source.
//
dcl-proc BIRDIE_addParameters;
    dcl-pi *n;
        src likeds(SOURCE_t);
        level int(10) const;
        action varchar(10) const;
        upper varchar(10) const;
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    select;
    when action = CNST_ADD;
        BIRDIE_addLine(src:level:'record likeds(' + upper + '_t) const;');
        if BIRDIE_hasNulls(table);
            BIRDIE_addLine(src:level:'nulls likeds(' + upper + '_nulls_t) const;');
        endif;
        // Generated value of the identity column
        z = BIRDIE_getIdentity(table);
        if z > 0;
            BIRDIE_addLine(src:level:BIRDIE_getDefName(table.column(z).name:*on) + ' ' +
                table.column(z).type + ';');
        endif;
    when action = CNST_UPDATE;
        BIRDIE_addColumns(src:level:table:*on);
        BIRDIE_addLine(src:level:'record likeds(' + upper + '_t) const;');
        if BIRDIE_hasNulls(table);
            BIRDIE_addLine(src:level:'nulls likeds(' + upper + '_nulls_t) const;');
        endif;
    when action = CNST_REMOVE;
        BIRDIE_addColumns(src:level:table:*on);
    when action = CNST_RETRIEVE;
        BIRDIE_addColumns(src:level:table:*on);
        BIRDIE_addLine(src:level:'record likeds(' + upper + '_t);');
        if BIRDIE_hasNulls(table);
            BIRDIE_addLine(src:level:'nulls likeds(' + upper + '_nulls_t);');
        endif;
    endsl;

end-proc;

// 
// BIRDIE_addPrototype : Adds a prototype to the source.
//
dcl-proc BIRDIE_addPrototype;
    dcl-pi *n;
        src likeds(SOURCE_t);
        action varchar(10) const;
        text varchar(60) const;
        upper varchar(10) const;
        table likeds(TABLE_t);
    end-pi;

    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'// ' + text);
    BIRDIE_addLine(src:0:'dcl-pr ' + upper + action + ' like(' + upper + '_status_t);');
    BIRDIE_addParameters(src:1:action:upper:table);
    BIRDIE_addLine(src:0:'end-pr;');

end-proc;

// 
// BIRDIE_addProcedure : Adds a procedure to the source.
//
dcl-proc BIRDIE_addProcedure;
    dcl-pi *n;
        src likeds(SOURCE_t);
        action varchar(10) const;
        text varchar(60) const;
        upper varchar(10) const;
        lower varchar(10) const;
        table likeds(TABLE_t);
    end-pi;
    dcl-s z int(10);

    BIRDIE_addHeading(src:upper + action + ' : ' + text);
    BIRDIE_addLine(src:0:'dcl-proc ' + upper + action + ' export;');
    BIRDIE_addLine(src:1:'dcl-pi *n like(' + upper + '_status_t);');
    BIRDIE_addParameters(src:2:action:upper:table);
    BIRDIE_addLine(src:1:'end-pi;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addBeforeSql(src:action:upper:table);
    BIRDIE_addLine(src:1:'exec sql');

    select;
    when action = CNST_ADD;
        BIRDIE_addLine(src:2:'insert into ' + lower);
        BIRDIE_addList(src:'       (':')':table);
        if BIRDIE_hasNulls(table);
            BIRDIE_addHostList(src:'values (':');':table);
        else;
            BIRDIE_addLine(src:2:'values (:record);');
        endif;
        z = BIRDIE_getIdentity(table);
        if z > 0;
            BIRDIE_addCheck(src:upper);
            BIRDIE_addLine(src:1:'exec sql');
            BIRDIE_addLine(src:2:'values identity_val_local()');
            BIRDIE_addLine(src:2:'  into :' + table.column(z).name + ';');
        endif;
    when action = CNST_UPDATE;
        BIRDIE_addLine(src:2:'update ' + lower);
        BIRDIE_addSet(src:table);
        BIRDIE_addWhere(src:table);
    when action = CNST_REMOVE;
        BIRDIE_addLine(src:2:'delete from ' + lower);
        BIRDIE_addWhere(src:table);
    when action = CNST_RETRIEVE;
        BIRDIE_addList(src:'select ':'':table);
        if BIRDIE_hasNulls(table);
            BIRDIE_addHostList(src:'  into ':'':table);
        else;
            BIRDIE_addLine(src:2:'  into :record');
        endif;
        BIRDIE_addLine(src:2:'  from ' + lower);
        BIRDIE_addWhere(src:table);
    endsl;

    BIRDIE_addCheck(src:upper);
    if action = CNST_RETRIEVE and BIRDIE_hasNulls(table);
        BIRDIE_addAfterSelect(src:table);
    endif;
    BIRDIE_addLine(src:1:'return ' + upper + '_OK;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'end-proc;');

end-proc;

// 
// BIRDIE_generateHeader : Generates the source of the prototypes.
//
dcl-proc BIRDIE_generateHeader;
    dcl-pi *n;
        src likeds(SOURCE_t);
        upper varchar(10) const;
        table likeds(TABLE_t);
    end-pi;

    clear src;
    BIRDIE_addLine(src:0:'**free');
    BIRDIE_addLine(src:0:'// ' + CNST_MARK + CNST_MARK_TEXT);
    BIRDIE_addLine(src:0:'// Table: ' + upper);
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'/if defined(' + upper + '_H)');
    BIRDIE_addLine(src:0:'/eof');
    BIRDIE_addLine(src:0:'/endif');
    BIRDIE_addLine(src:0:'/define ' + upper + '_H');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'// Result of the procedures: OK, NOTFOUND, or the SQLCODE (negative) if error');
    BIRDIE_addLine(src:0:'dcl-s ' + upper + '_status_t int(10) template;');
    BIRDIE_addLine(src:0:'dcl-c ' + upper + '_OK 0;');
    BIRDIE_addLine(src:0:'dcl-c ' + upper + '_NOTFOUND 100;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'dcl-ds ' + upper + '_t qualified template;');
    BIRDIE_addColumns(src:1:table:*off);
    BIRDIE_addLine(src:0:'end-ds;');

    if BIRDIE_hasNulls(table);
        BIRDIE_addLine(src:0:'');
        BIRDIE_addLine(src:0:'// *on = the column is NULL');
        BIRDIE_addLine(src:0:'dcl-ds ' + upper + '_nulls_t qualified template;');
        BIRDIE_addNulls(src:1:table:'ind');
        BIRDIE_addLine(src:0:'end-ds;');
    endif;

    BIRDIE_addPrototype(src:CNST_ADD:CNST_ADD_TEXT:upper:table);
    if BIRDIE_hasUpdate(table);
        BIRDIE_addPrototype(src:CNST_UPDATE:CNST_UPDATE_TEXT:upper:table);
    endif;
    BIRDIE_addPrototype(src:CNST_REMOVE:CNST_REMOVE_TEXT:upper:table);
    BIRDIE_addPrototype(src:CNST_RETRIEVE:CNST_RETRIEVE_TEXT:upper:table);

end-proc;

// 
// BIRDIE_generateModule : Generates the source of the procedures.
//
dcl-proc BIRDIE_generateModule;
    dcl-pi *n;
        src likeds(SOURCE_t);
        upper varchar(10) const;
        lower varchar(10) const;
        qcpyspf varchar(10) const;
        table likeds(TABLE_t);
    end-pi;

    clear src;
    BIRDIE_addLine(src:0:'**free');
    BIRDIE_addLine(src:0:'// ' + CNST_MARK + CNST_MARK_TEXT);
    BIRDIE_addLine(src:0:'// Table: ' + upper);
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'ctl-opt nomain;');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'/copy ' + qcpyspf + ',' + lower + '_h');
    BIRDIE_addLine(src:0:'');
    BIRDIE_addLine(src:0:'exec sql');
    BIRDIE_addLine(src:1:'set option commit = *none, datfmt = *iso, timfmt = *iso;');

    BIRDIE_addProcedure(src:CNST_ADD:CNST_ADD_TEXT:upper:lower:table);
    if BIRDIE_hasUpdate(table);
        BIRDIE_addProcedure(src:CNST_UPDATE:CNST_UPDATE_TEXT:upper:lower:table);
    endif;
    BIRDIE_addProcedure(src:CNST_REMOVE:CNST_REMOVE_TEXT:upper:lower:table);
    BIRDIE_addProcedure(src:CNST_RETRIEVE:CNST_RETRIEVE_TEXT:upper:lower:table);
    if BIRDIE_hasNulls(table);
        BIRDIE_addSqlNull(src:upper);
    endif;

end-proc;

// 
// BIRDIE_getSignature : Returns the signature of the service program: name of the
// table and a hash (8 hex digits) of its structure. If the structure changes, the
// signature changes, and programs bound to the previous one must be created again.
//
dcl-proc BIRDIE_getSignature;
    dcl-pi *n varchar(16);
        upper varchar(10) const;
        table likeds(TABLE_t);
    end-pi;
    dcl-s hash uns(20);
    dcl-s hex varchar(8);
    dcl-s digit int(10);
    dcl-s z int(10);

    hash = BIRDIE_addHash(0:CNST_INTERFACE);
    for z = 1 to table.count;
        hash = BIRDIE_addHash(hash:table.column(z).name + ' ' + table.column(z).type +
            ' ' + table.column(z).isidentity + table.column(z).isprimary + ';');
        if table.column(z).isnullable;
            hash = BIRDIE_addHash(hash:'NULL;');
        endif;
    endfor;

    // Parameters follow the order of the key. If it is not the one of the table,
    // it is part of the signature (other tables keep the one of version 0.4).
    if not BIRDIE_isKeyInOrder(table);
        for z = 1 to table.count;
            if table.column(z).isprimary;
                hash = BIRDIE_addHash(hash:'KEY ' + %char(table.column(z).keypos) + ';');
            endif;
        endfor;
    endif;

    for z = 1 to 8;
        digit = %rem(hash:16);
        hex = %subst('0123456789ABCDEF':digit + 1:1) + hex;
        hash = %div(hash:16);
    endfor;

    return upper + hex;

end-proc;

// 
// BIRDIE_addHash : Adds a text to a hash (result is always less than 2**32).
//
dcl-proc BIRDIE_addHash;
    dcl-pi *n uns(20);
        hash uns(20) const;
        text varchar(200) const;
    end-pi;
    dcl-ds byte qualified;
        code uns(3);
        letter char(1) overlay(code);
    end-ds;
    dcl-s result uns(20);
    dcl-s z int(10);

    result = hash;
    for z = 1 to %len(text);
        byte.letter = %subst(text:z:1);
        result = %rem(result * 257 + byte.code:4294967291);
    endfor;

    return result;

end-proc;

// 
// BIRDIE_generateBinder : Generates the binder source.
//
dcl-proc BIRDIE_generateBinder;
    dcl-pi *n;
        src likeds(SOURCE_t);
        upper varchar(10) const;
        table likeds(TABLE_t);
    end-pi;

    clear src;
    BIRDIE_addLine(src:0:'/* ' + CNST_MARK + CNST_MARK_TEXT + ' */');
    BIRDIE_addLine(src:0:'strpgmexp pgmlvl(*current) signature(''' +
        BIRDIE_getSignature(upper:table) + ''')');
    BIRDIE_addLine(src:1:'export symbol(' + upper + CNST_ADD + ')');
    if BIRDIE_hasUpdate(table);
        BIRDIE_addLine(src:1:'export symbol(' + upper + CNST_UPDATE + ')');
    endif;
    BIRDIE_addLine(src:1:'export symbol(' + upper + CNST_REMOVE + ')');
    BIRDIE_addLine(src:1:'export symbol(' + upper + CNST_RETRIEVE + ')');
    BIRDIE_addLine(src:0:'endpgmexp');

end-proc;

// 
// BIRDIE_checkWidth : Checks that all the lines fit in the source file.
//
dcl-proc BIRDIE_checkWidth;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        src likeds(SOURCE_t);
        msg like(MESSAGE_t);
    end-pi;
    dcl-s widlib char(10);
    dcl-s widfile char(10);
    dcl-s widlength int(10);
    dcl-s z int(10);
    dcl-s error like(ERROR_t);

    widlib = %upper(library);
    widfile = %upper(srcpf);

    exec sql
        select length into :widlength
        from qsys2.syscolumns
        where system_table_schema = :widlib and
              system_table_name = :widfile and
              column_name = 'SRCDTA';
    if sqlcod <> 0;
        msg = 'Source file ' + %trim(widlib) + '/' + %trim(widfile) + ' not found.';
        error = *on;
        return error;
    endif;

    for z = 1 to src.count;
        if %len(src.line(z)) > widlength;
            msg = 'Source file ' + %trim(widlib) + '/' + %trim(widfile) +
                ' is too narrow. It needs lines of ' + %char(%len(src.line(z))) + ' characters.';
            error = *on;
            return error;
        endif;
    endfor;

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

    // It is not an error if the alias does not exist
    exec sql
        drop alias QTEMP.SRCBIRDIE;

    stm1 = 'CREATE ALIAS QTEMP.SRCBIRDIE FOR ' + %trim(file) + '(' +
        %trim(member) + ')';

    exec sql
        prepare salias from :stm1;
    if sqlcod >= 0;
        exec sql
            execute salias;
    endif;

    error = (sqlcod < 0);
    return error;

end-proc;

// 
// BIRDIE_removesALIAStomember : Removes alias to member for source physical file 
//
dcl-proc BIRDIE_removesALIAStomember;

    exec sql
        drop alias QTEMP.SRCBIRDIE;

end-proc;

// 
// BIRDIE_writeSource : Writes the source into the member (it must exist and be empty).
//
dcl-proc BIRDIE_writeSource;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        src likeds(SOURCE_t);
        msg like(MESSAGE_t);
    end-pi;
    dcl-s wrtstm varchar(100);
    dcl-s wrtseq int(10);
    dcl-s wrtline like(LINE_t);
    dcl-s filedot char(21);
    dcl-s error like(ERROR_t);

    filedot = %trim(library) + '.' + %trim(srcpf);
    error = BIRDIE_createALIAStomember(filedot:member);

    if not error;
        wrtstm = 'INSERT INTO QTEMP.SRCBIRDIE VALUES ( ?, 0, ? )';
        exec sql
            prepare sinsert from :wrtstm;
        error = (sqlcod < 0);
    endif;

    if not error;
        for wrtseq = 1 to src.count;
            wrtline = src.line(wrtseq);
            exec sql
                execute sinsert using :wrtseq, :wrtline;
            if sqlcod < 0;
                error = *on;
                leave;
            endif;
        endfor;
    endif;

    if error;
        msg = 'Error writing member ' + %trim(srcpf) + '(' + %trim(member) +
            '). SQLCODE ' + %char(sqlcod) + '.';
    endif;

    BIRDIE_removesALIAStomember();

    return error;

end-proc;

// 
// BIRDIE_runCommand : Runs a CL command. Messages of the command stay in the joblog.
//
dcl-proc BIRDIE_runCommand;
    dcl-pi *n like(ERROR_t);
        cmd varchar(500) const;
    end-pi;
    dcl-pr QCMDEXC extpgm('QCMDEXC');
        *n char(500) const;
        *n packed(15:5) const;
    end-pr;
    dcl-s error like(ERROR_t);

    monitor;
        QCMDEXC(cmd:%len(cmd));
    on-error;
        error = *on;
    endmon;

    return error;

end-proc;

// 
// BIRDIE_checkMark : Checks that the member was generated by BIRDIE (or it is empty).
//
dcl-proc BIRDIE_checkMark;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        srcpf char(10) const;
        member char(10) const;
        msg like(MESSAGE_t);
    end-pi;
    dcl-s mrkstm varchar(500);
    dcl-s mrkcount int(10);
    dcl-s filedot char(21);
    dcl-s error like(ERROR_t);

    filedot = %trim(library) + '.' + %trim(srcpf);
    error = BIRDIE_createALIAStomember(filedot:member);

    // The mark must be in the first lines of the member
    mrkstm = 'values (select case when count(*) = 0 then 1 else ' +
        'sum(case when rrn(s) <= 5 and srcdta like ''%' + CNST_MARK +
        '%'' then 1 else 0 end) end from QTEMP.SRCBIRDIE s) into ?';

    if not error;
        exec sql
            prepare smark from :mrkstm;
    endif;
    if sqlcod >= 0;
        exec sql
            execute smark using :mrkcount;
    endif;

    if sqlcod < 0;
        msg = 'Error reading member ' + %trim(srcpf) + '(' + %trim(member) +
            '). SQLCODE ' + %char(sqlcod) + '.';
        error = *on;
    elseif mrkcount = 0;
        msg = 'Member ' + %trim(srcpf) + '(' + %trim(member) +
            ') was not generated by BIRDIE. It will not be replaced.';
        error = *on;
    endif;

    BIRDIE_removesALIAStomember();

    return error;

end-proc;

// 
// BIRDIE_checkObject : Checks if the service program can be created.
//
dcl-proc BIRDIE_checkObject;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        replace char(4) const;
        msg like(MESSAGE_t);
    end-pi;
    dcl-s objlib varchar(10);
    dcl-s objname varchar(10);
    dcl-s objcount int(10);
    dcl-s objmark int(10);
    dcl-s objmask varchar(50);
    dcl-s error like(ERROR_t);

    objlib = %trim(%upper(library));
    objname = %trim(%upper(file));
    objmask = CNST_MARK + '%';

    exec sql
        select count(*),
               coalesce(sum(case when objtext like :objmask then 1 else 0 end), 0)
        into :objcount, :objmark
        from table(qsys2.object_statistics(:objlib, '*SRVPGM', :objname)) x;

    select;
    when sqlcod < 0;
        msg = 'Error checking *SRVPGM ' + objlib + '/' + objname +
            '. SQLCODE ' + %char(sqlcod) + '.';
        error = *on;
    when objcount > 0 and replace <> '*YES';
        msg = 'Already exists: *SRVPGM ' + objlib + '/' + objname +
            '. Use replace *YES to overwrite.';
        error = *on;
    when objcount > 0 and objmark = 0;
        msg = '*SRVPGM ' + objlib + '/' + objname +
            ' was not generated by BIRDIE. It will not be replaced.';
        error = *on;
    endsl;

    return error;

end-proc;

// 
// BIRDIE_createObject : Creates the service program in the library, from the generated sources.
//
dcl-proc BIRDIE_createObject;
    dcl-pi *n like(ERROR_t);
        library char(10) const;
        file char(10) const;
        tablelib char(10) const;
        qrpglespf char(10) const;
        qsrvspf char(10) const;
        msg like(MESSAGE_t);
    end-pi;
    dcl-s oldcurlib varchar(10);
    dcl-s lib varchar(10);
    dcl-s name varchar(10);
    dcl-s added ind;
    dcl-s error like(ERROR_t);

    lib = %trim(%upper(library));
    name = %trim(%upper(file));

    // The library must be found when compiling (/copy and table).
    exec sql
        select system_schema_name into :oldcurlib
        from qsys2.library_list_info
        where type = 'CURRENT';
    if sqlcod < 0;
        msg = 'Sources written, but the current library could not be retrieved.';
        error = *on;
        return error;
    endif;
    if sqlcod = 100;
        oldcurlib = '*CRTDFT';
    endif;

    error = BIRDIE_runCommand('CHGCURLIB CURLIB(' + lib + ')');

    // If the library of the table is another one, it is added to the library list.
    // It fails if it was there already: then, it must not be removed at the end.
    if not error and %upper(tablelib) <> lib;
        added = not BIRDIE_runCommand('ADDLIBLE LIB(' + %trim(tablelib) + ') POSITION(*LAST)');
    endif;

    if not error;
        error = BIRDIE_runCommand('CRTSQLRPGI OBJ(QTEMP/' + name + ') SRCFILE(' + lib + '/' +
            %trim(%upper(qrpglespf)) + ') SRCMBR(' + name +
            ') COMMIT(*NONE) OBJTYPE(*MODULE) RPGPPOPT(*LVL2) DBGVIEW(*SOURCE)');
    endif;

    if not error;
        error = BIRDIE_runCommand('CRTSRVPGM SRVPGM(' + lib + '/' + name + ') MODULE(QTEMP/' +
            name + ') EXPORT(*SRCFILE) SRCFILE(' + lib + '/' + %trim(%upper(qsrvspf)) +
            ') SRCMBR(' + name + ') TEXT(''' + CNST_MARK + ''')');
        BIRDIE_runCommand('DLTMOD MODULE(QTEMP/' + name + ')');
    endif;

    if error;
        msg = 'Sources written, but the compilation failed. See the joblog.';
    endif;

    if added;
        BIRDIE_runCommand('RMVLIBLE LIB(' + %trim(tablelib) + ')');
    endif;
    BIRDIE_runCommand('CHGCURLIB CURLIB(' + oldcurlib + ')');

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
    error = BIRDIE_runCommand(clrcmd);
    if error;
        msg = 'Error clearing member ' + %trim(srcpf) + '(' + %trim(member) +
            '). See the joblog.';
    endif;

    return error;

end-proc;

// 
// BIRDIE_prepareMembers : Checks the three source members before writing anything.
// If any of them exists, they are cleared only when replace is *YES. Missing ones are created.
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
    dcl-s types char(10) dim(3);
    dcl-s found ind dim(3);
    dcl-s locked ind dim(3);
    dcl-s list varchar(100);
    dcl-s z int(10);
    dcl-s error like(ERROR_t);

    srcpfs(1) = qcpyspf;
    members(1) = fileh;
    srcpfs(2) = qrpglespf;
    members(2) = file;
    srcpfs(3) = qsrvspf;
    members(3) = file;
    types(1) = 'RPGLE';
    types(2) = 'SQLRPGLE';
    types(3) = 'BND';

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

    // Only sources generated by BIRDIE can be replaced
    for z = 1 to 3;
        if found(z);
            error = BIRDIE_checkMark(library:srcpfs(z):members(z):msg);
            if error;
                return error;
            endif;
        endif;
    endfor;

    // Locks all the members before clearing any of them
    for z = 1 to 3;
        if found(z);
            error = BIRDIE_runCommand('ALCOBJ OBJ((' + %trim(library) + '/' + %trim(srcpfs(z)) +
                ' *FILE *EXCL ' + %trim(members(z)) + ')) WAIT(0)');
            if error;
                msg = 'Member ' + %trim(srcpfs(z)) + '(' + %trim(members(z)) + ') is in use.';
                leave;
            endif;
            locked(z) = *on;
        endif;
    endfor;

    if not error;
        for z = 1 to 3;
            if found(z);
                error = BIRDIE_clearMember(library:srcpfs(z):members(z):msg);
            else;
                error = BIRDIE_runCommand('ADDPFM FILE(' + %trim(library) + '/' + %trim(srcpfs(z)) +
                    ') MBR(' + %trim(members(z)) + ') SRCTYPE(' + %trim(types(z)) +
                    ') TEXT(''' + CNST_MARK + ' for table ' + %trim(file) + ''')');
                if error;
                    msg = 'Error creating member ' + %trim(srcpfs(z)) + '(' +
                        %trim(members(z)) + '). See the joblog.';
                endif;
            endif;
            if error;
                leave;
            endif;
        endfor;
    endif;

    for z = 1 to 3;
        if locked(z);
            BIRDIE_runCommand('DLCOBJ OBJ((' + %trim(library) + '/' + %trim(srcpfs(z)) +
                ' *FILE *EXCL ' + %trim(members(z)) + '))');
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
        tolib char(10) const;
        createSRVPGM char(1) const;
        replace char(4) const;
        msg like(MESSAGE_t);
        qcpyspf char(10) const;
        qrpglespf char(10) const;
        qsrvspf char(10) const;
    end-pi;
    dcl-s upper varchar(10);
    dcl-s lower varchar(10);
    dcl-s fileh char(10);
    dcl-s error like(ERROR_t);
    dcl-ds table likeds(TABLE_t);
    dcl-ds header likeds(SOURCE_t);
    dcl-ds module likeds(SOURCE_t);
    dcl-ds binder likeds(SOURCE_t);

    msg = 'Unexpected error. See the joblog.';

    monitor;
        if replace <> '*YES' and replace <> '*NO';
            msg = 'Replace must be *YES or *NO.';
            error = *on;
            return error;
        endif;

        // Module and binder sources have the same member name
        if %upper(qrpglespf) = %upper(qsrvspf);
            msg = 'The source files for module and binder must be different.';
            error = *on;
            return error;
        endif;

        // Name of table must be 8 characters length or less
        upper = %trim(%upper(file));
        lower = %lower(upper);
        if %len(upper) > 8;
            msg = 'The table name is longer than 8 characters.';
            error = *on;
            return error;
        endif;
        fileh = upper + '_H';

        // Retrieves and validates the columns of the table
        error = BIRDIE_getFileInfo(library:file:table:msg);
        if error;
            return error;
        endif;

        // Generates all the sources, nothing is written yet
        BIRDIE_generateHeader(header:upper:table);
        BIRDIE_generateModule(module:upper:lower:%trim(%lower(qcpyspf)):table);
        BIRDIE_generateBinder(binder:upper:table);

        // Checks that the sources fit in the source files
        error = BIRDIE_checkWidth(tolib:qcpyspf:header:msg);
        if error;
            return error;
        endif;
        error = BIRDIE_checkWidth(tolib:qrpglespf:module:msg);
        if error;
            return error;
        endif;
        error = BIRDIE_checkWidth(tolib:qsrvspf:binder:msg);
        if error;
            return error;
        endif;

        // If the object is going to be created, checks that it can be
        if createSRVPGM = 'Y';
            error = BIRDIE_checkObject(tolib:file:replace:msg);
            if error;
                return error;
            endif;
        endif;

        // Checks the members and leaves them ready (created and empty)
        error = BIRDIE_prepareMembers(tolib:file:fileh:qcpyspf:qrpglespf:qsrvspf:replace:msg);
        if error;
            return error;
        endif;

        // Writes the sources
        error = BIRDIE_writeSource(tolib:qcpyspf:fileh:header:msg);
        if error;
            return error;
        endif;
        error = BIRDIE_writeSource(tolib:qrpglespf:file:module:msg);
        if error;
            return error;
        endif;
        error = BIRDIE_writeSource(tolib:qsrvspf:file:binder:msg);
        if error;
            return error;
        endif;

        // If indicated, the program creates automatically the SRVPGM
        if createSRVPGM = 'Y';
            error = BIRDIE_createObject(tolib:file:library:qrpglespf:qsrvspf:msg);
            if error;
                return error;
            endif;
        endif;

        msg = '';

    on-error;
        error = *on;
        return error;
    endmon;

    return error;

end-proc;
