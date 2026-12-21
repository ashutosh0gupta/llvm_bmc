-- Sine and cosine of any bounded angle stay between -1 and 1.
-- expected: SUCCESSFUL

with Ada.Numerics.Generic_Elementary_Functions;

procedure Sin1 is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   Angle, S, C : Float32;

begin
   Angle := nondet;
   Ignore := assume (Angle >= -10.0 and Angle <= 10.0);
   S := Fun.Sin (Angle);
   C := Fun.Cos (Angle);
   pragma Assert (S >= -1.0 and S <= 1.0);
   pragma Assert (C >= -1.0 and C <= 1.0);
end Sin1;
