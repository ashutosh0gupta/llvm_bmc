-- Wrong on purpose: the sine of an angle can be above 0.5.
-- expected: FAILED

with Ada.Numerics.Generic_Elementary_Functions;

procedure Sin1_Neg is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   Angle, S : Float32;

begin
   Angle := nondet;
   Ignore := assume (Angle >= -10.0 and Angle <= 10.0);
   S := Fun.Sin (Angle);
   pragma Assert (S <= 0.5);
end Sin1_Neg;
