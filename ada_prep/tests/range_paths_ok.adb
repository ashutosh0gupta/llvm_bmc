-- K follows X on each path: K = 1 only when X < 1. Only a path by path
-- view sees it; one range for K and one for X does not.
-- expected: SUCCESSFUL
-- unwind: 1

with Ada.Numerics.Generic_Elementary_Functions;

package body Range_paths_ok is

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
      Ignore := assume (X >= 0.0 and X < 3.0);
      if X < 1.0 then
         K := 1;
      elsif X < 2.0 then
         K := 2;
      else
         K := 3;
      end if;
      pragma Assert (K /= 1 or X < 1.0);
      pragma Assert (K /= 3 or X >= 2.0);
   end Run;

end Range_paths_ok;
