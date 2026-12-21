; ModuleID = 'examples/ada_fixed/packtst.ll'
source_filename = "examples/ada_fixed/packtst.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

@packtst_E = dso_local global i16 0, align 2

; Function Attrs: uwtable
define dso_local void @packtst__temp() #0 {
entry:
  ret void
}

attributes #0 = { uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
