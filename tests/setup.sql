-- Tables for the tests of Birdie. TESTLIB is replaced by the test library.

-- SQL table: identity in the key, several types, a column named like an opcode
create table TESTLIB.TSTSQL (
  empresa decimal(3,0)  not null,
  id      integer       not null generated always as identity,
  importe decimal(11,2) not null,
  alta    date          not null,
  cambio  timestamp     not null,
  read    char(1)       not null,
  primary key (empresa, id)
);

-- Columns that allow NULL
create table TESTLIB.TSTNULL (
  id      integer       not null generated always as identity,
  nombre  varchar(50)   not null,
  email   varchar(100),
  limite  decimal(9,2),
  activo  char(1)       not null,
  baja    date,
  read    integer,
  primary key (id)
);

-- The key is not in the order of the columns: parameters follow the key
create table TESTLIB.TSTORDER (
  linea  integer     not null,
  pedido integer     not null,
  texto  varchar(20) not null,
  primary key (pedido, linea)
);

-- No key
create table TESTLIB.TSTNOKEY (
  a integer not null,
  b char(5) not null
);

-- For REPLACE and CREATE
create table TESTLIB.TSTMARK (
  id   integer  not null primary key,
  name char(10) not null
);

create table TESTLIB.TSTNOOBJ (
  id   integer  not null primary key,
  name char(10) not null
);

-- Raw records, to write corrupt data into TSTBAD (zoned field with blanks)
create table TESTLIB.TSTRAW (
  data char(11) not null
);

insert into TESTLIB.TSTRAW values ('000001     ');

-- 300 columns: odd ones are decimal, even ones are char and allow NULL
begin
  declare stmt varchar(32000);
  declare i integer default 1;
  set stmt = 'create table TESTLIB.TSTBIG (id integer not null primary key';
  while i <= 300 do
    set stmt = stmt || ', c' || lpad(varchar(i), 3, '0') ||
      case when mod(i, 2) = 0 then ' char(10)' else ' decimal(7,2) not null' end;
    set i = i + 1;
  end while;
  set stmt = stmt || ')';
  execute immediate stmt;
end;
