with library;
use library;

package body seq1 is

procedure proc1 is

   Temp1, Temp2 : Unsigned_16;

   begin
     
       Input_Event       :=  Bit_And(Evntnumother, 16#00FF#);
       Input_Eventc      :=  Bit_And(Evntnumotherc, 16#00FF#);
       
       Temp1 := Bit_And(Evntnumother, 16#FF00#);
       
       if (Temp1 = 16#AA00#) then
             OtherMMCPillBoxSts  := Setflag;
             OtherMMCPillBoxStsC := NotSetflag;
       else
             OtherMMCPillBoxSts  := NotSetflag;
             OtherMMCPillBoxStsC := Setflag;
       end if; 

       if (Input_Event + Input_EventC /= 16#FFFF#) then
	      Err_Flag := 16#0001#;
       end if;      
   end proc1;

procedure seq1_driver is

   begin

      Evntnumother  := 16#5511#;
      Evntnumotherc := 16#AAEE#;
      proc1;

end seq1_driver;

   -- Checks added for verification. The code above is unchanged.

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function Assume (B : Boolean) return Boolean;
   pragma Import (C, Assume, "assume");
   function Nondet_Ushort return Unsigned_16;
   pragma Import (C, Nondet_Ushort, "__VERIFIER_nondet_ushort");
   Ignore : Boolean;

   -- A word sent with its exact complement is consistent, so Err_Flag should
   -- stay 0. proc1 adds the two low bytes, which can never make 16#FFFF#.
   procedure Check_Consistent is
   begin
      Evntnumother := Nondet_Ushort;
      Evntnumotherc := not Evntnumother;
      Err_Flag := 0;
      proc1;
      pragma Assert (Err_Flag = 0);
   end Check_Consistent;

   -- The pill box status always goes out with its complement.
   procedure Check_PillBox is
   begin
      Evntnumother := Nondet_Ushort;
      Evntnumotherc := Nondet_Ushort;
      proc1;
      pragma Assert (OtherMMCPillBoxSts + OtherMMCPillBoxStsC = 16#FFFF#);
      pragma Assert (Input_Event <= 16#FF# and Input_EventC <= 16#FF#);
   end Check_PillBox;

end seq1;
