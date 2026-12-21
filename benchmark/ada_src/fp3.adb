-- The square root of a number from 0 to 100 is never negative.
-- True, but one check on the square root itself does not finish in a minute.
-- expected: SUCCESSFUL

with Ada.Numerics.Generic_Elementary_Functions;

procedure Fp3 is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   X, Root : Float32;

begin
   X := nondet;
   Ignore := assume (X >= 0.0 and X <= 100.0);
   Root := Fun.Sqrt (X);
   pragma Assert (Root >= 0.0);
end Fp3;
