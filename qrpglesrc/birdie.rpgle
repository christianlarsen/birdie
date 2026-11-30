**free
// BIRDIE : Command processing program of the command BIRDIE.
ctl-opt main(birdie);

/include "qcpylesrc/birdie_h.rpgle"

dcl-proc birdie;
    dcl-pi birdie;
        qtable likeds(QUALIFIED_t) const;
        tolib char(10) const;
        qcpyspf char(10) const;
        qrpglespf char(10) const;
        qsrvspf char(10) const;
        replace char(4) const;
        create char(4) const;
    end-pi;
    dcl-s error like(ERROR_t);
    dcl-s msg like(MESSAGE_t);
    dcl-s tolib_p char(10);
    dcl-s createSRVPGM char(1) inz('N');

    tolib_p = tolib;
    if tolib = '*TABLELIB';
        tolib_p = qtable.library;
    endif;

    if create = '*YES';
        createSRVPGM = 'Y';
    endif;

    error = BIRDIE_createSrcSRVPGM(qtable.library:qtable.name:tolib_p:createSRVPGM:
        replace:msg:qcpyspf:qrpglespf:qsrvspf);

    // Errors are escape messages, so they can be monitored from a CL program
    if error;
        snd-msg *escape msg %target(*self:2);
    elseif createSRVPGM = 'Y';
        snd-msg 'Sources and SRVPGM created.' %target(*self:2);
    else;
        snd-msg 'Sources created.' %target(*self:2);
    endif;

end-proc;
