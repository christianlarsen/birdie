**free
// Table with 300 columns, half of them allow NULL
ctl-opt main(RUNBIG);

/copy qcpylesrc,tstbig_h
/include "tests/check.rpgle"

dcl-proc RUNBIG;
   dcl-ds rec likeds(TSTBIG_t) inz;
   dcl-ds nulls likeds(TSTBIG_nulls_t) inz;
   dcl-ds back likeds(TSTBIG_t) inz;
   dcl-ds backnulls likeds(TSTBIG_nulls_t) inz;
   dcl-s result int(10);

   rec.id = 1;
   rec.c001 = 1.25;
   rec.c002 = 'two';
   rec.c299 = 299.99;
   rec.c300 = 'last';
   nulls.c004 = *on;

   result = TSTBIG_Add(rec : nulls);
   TEST_check('Add returns ' + %char(result) : result = TSTBIG_OK);

   result = TSTBIG_Retrieve(1 : back : backnulls);
   TEST_check('Retrieve returns ' + %char(result) : result = TSTBIG_OK);
   TEST_check('Retrieve gets the data' : back.c001 = 1.25 and back.c002 = 'two'
              and back.c299 = 299.99 and back.c300 = 'last');
   TEST_check('Retrieve gets NULL' : backnulls.c004 and not backnulls.c002
              and not backnulls.c300);

   result = TSTBIG_Remove(1);
   TEST_check('Remove returns ' + %char(result) : result = TSTBIG_OK);

   if TEST_failures <> '';
      snd-msg *escape 'FAILED: ' + TEST_failures %target(*self:2);
   endif;
end-proc;
