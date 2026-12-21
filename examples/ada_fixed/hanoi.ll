; ModuleID = 'examples/ada_fixed/hanoi.ll'
source_filename = "examples/ada_fixed/hanoi.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

; Function Attrs: uwtable
define dso_local void @_ada_hanoi() #0 {
entry:
  %ignore = alloca i8, align 1
  %0 = call i16 @hanoi__hano(i16 3, i16 1, i16 2, i16 3)
  %1 = icmp eq i16 %0, 7
  %2 = zext i1 %1 to i8
  %3 = call i8 @assert(i8 %2)
  store i8 %3, ptr %ignore, align 1, !tbaa !3
  ret void
}

; Function Attrs: uwtable
define internal i16 @hanoi__hano(i16 %n, i16 %a, i16 %b, i16 %c) #0 {
entry:
  %0 = icmp sgt i16 %n, 1
  br i1 %0, label %1, label %8

1:                                                ; preds = %entry
  %2 = sub nsw i16 %n, 1
  %3 = call i16 @hanoi__hano(i16 %2, i16 %a, i16 %c, i16 %b)
  %4 = add nsw i16 %3, 1
  %5 = sub nsw i16 %n, 1
  %6 = call i16 @hanoi__hano(i16 %5, i16 %c, i16 %b, i16 %a)
  %7 = add nsw i16 %4, %6
  ret i16 %7

8:                                                ; preds = %entry
  ret i16 1

9:                                                ; No predecessors!
  ret i16 undef
}

; Function Attrs: uwtable
declare i8 @assert(i8) #0

attributes #0 = { uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!4, !4, i64 0, i64 1}
!4 = !{!5, i64 1, !"boolean#T0"}
!5 = !{!6, i64 1, !"boolean#TN"}
!6 = !{!"Ada Root"}
