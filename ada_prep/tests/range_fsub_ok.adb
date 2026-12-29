-- K is 1 only when 297.012 - X < 5, that is X above 292.012. Needs the
-- subtraction run backwards.
-- expected: SUCCESSFUL
-- unwind: 1

with Ada.Numerics.Generic_Elementary_Functions;

package body Range_fsub_ok is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   type Counter is mod 2**16;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_float return Float32;
   pragma Import (C, nondet_float, "__VERIFIER_nondet_float");
   function nondet_counter return Counter;
   pragma Import (C, nondet_counter, "__VERIFIER_nondet_ushort");
   Ignore : Boolean;

   X, Y : Float32;
   C    : Counter;
   K    : Integer;

   procedure Run is
   begin
      X := nondet_float;
      Ignore := assume (X >= 0.0 and X <= 297.0);
      K := 0;
      if 297.012 - X < 5.0 then
         K := 1;
      end if;
      pragma Assert (K = 0 or X > 292.0);
   end Run;

end Range_fsub_ok;
