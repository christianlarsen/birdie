**free
// Corrupt data (a zoned field with blanks) must be an error, never data
ctl-opt main(RUNBAD);

/copy qcpylesrc,tstbad_h
/include "tests/check.rpgle"

dcl-proc RUNBAD;
   dcl-ds rec likeds(TSTBAD_t) inz;
   dcl-s result int(10);

   result = TSTBAD_Retrieve(1 : rec);
   TEST_check('Retrieve corrupt data returns ' + %char(result) : result < 0);

   if TEST_failures <> '';
      snd-msg *escape 'FAILED: ' + TEST_failures %target(*self:2);
   endif;
end-proc;
