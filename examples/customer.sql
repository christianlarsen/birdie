-- Birdie example table. Replace MYLIB with your library.

create table MYLIB.CUSTOMER (
  id       integer       not null generated always as identity,
  name     varchar(50)   not null,
  country  char(2)       not null,
  balance  decimal(11,2) not null,
  created  date          not null,
  primary key (id)
);

-- Source files used by Birdie. Skip the ones that already exist.

call qsys2.qcmdexc('CRTSRCPF FILE(MYLIB/QCPYLESRC) RCDLEN(112)');
call qsys2.qcmdexc('CRTSRCPF FILE(MYLIB/QRPGLESRC) RCDLEN(112)');
call qsys2.qcmdexc('CRTSRCPF FILE(MYLIB/QSRVSRC) RCDLEN(112)');
