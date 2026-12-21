-- The program finds the greatest common divisor of 2 input integers.
-- Demonstration of function and procedure calls, recursion and if/else stmts.
-- I/O removed for BMC: the printed values are checked with assert() instead.

procedure Gcd is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   function Gcd1 (M, N : in Short_Integer) return Short_Integer is
   begin
      if N = 0 then
         return (M);
      else
         return (Gcd1 (N, M rem N));
      end if;
   end Gcd1;

begin
   Ignore := assert (Gcd1 (18, 27) = 9);
   Ignore := assert (Gcd1 (312, 2142) = 6);
   Ignore := assert (Gcd1 (61, 53) = 1);
   Ignore := assert (Gcd1 (98, 868) = 14);
end Gcd;
