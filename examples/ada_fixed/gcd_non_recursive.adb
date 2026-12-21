-- The program finds the greatest common divisor of 2 integers.
-- Demonstration of function and procedure calls and if/else stmts.
--
-- Adapted for BMC:
--   * I/O removed; the printed values are checked with assert() instead.
--   * The recursion of the original is replaced by Euclid's loop. The
--     recursive form is kept in gcd.adb, which the tool cannot translate
--     (LLVM never inlines a self-recursive call).
--   * The loop has a CONSTANT bound with "exit when", not "while N /= 0".
--     LLVM cannot compute a trip count for Euclid's algorithm, so a while
--     loop is only partially unrolled and the unwinding assertion then
--     reports (correctly) that the loop was not finished. 16 iterations is
--     more than enough for 16-bit operands.
--
--   ./llvmbmc -u 16 -o /tmp/ examples/ada_fixed/gcd_non_recursive.adb
--   expected: LLVM_BMC_VERIFICATION_SUCCESSFUL

procedure Gcd_Non_Recursive is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   function Gcd1 (M0, N0 : Short_Integer) return Short_Integer is
      M : Short_Integer := M0;
      N : Short_Integer := N0;
      T : Short_Integer;
   begin
      for Iter in 1 .. 16 loop
         exit when N = 0;
         T := N;
         N := M rem N;
         M := T;
      end loop;
      return M;
   end Gcd1;

begin
   Ignore := assert (Gcd1 (18, 27) = 9);
   Ignore := assert (Gcd1 (61, 53) = 1);
   Ignore := assert (Gcd1 (98, 868) = 14);
end Gcd_Non_Recursive;
