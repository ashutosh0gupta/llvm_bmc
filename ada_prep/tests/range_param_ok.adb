-- A float parameter of the entry holds a value of its subtype, so it is a
-- number and equals itself. llvmbmc takes this from the .adb; the .ll has to
-- say it too.
-- expected: SUCCESSFUL
-- unwind: 1

package body Range_param_ok is

   procedure Run (X : Float32) is
   begin
      pragma Assert (X = X);
   end Run;

end Range_param_ok;
