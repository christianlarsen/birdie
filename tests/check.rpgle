**free
// Checks used by the test programs. Each program ends with an escape message
// that lists the checks that failed.

dcl-s TEST_failures varchar(3000);

dcl-proc TEST_check;
   dcl-pi *n;
      description varchar(200) const;
      ok ind const;
   end-pi;

   if not ok;
      TEST_failures += description + '. ';
   endif;

end-proc;
