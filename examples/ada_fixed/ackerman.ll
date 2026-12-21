; ModuleID = 'examples/ada_fixed/ackerman.ll'
source_filename = "examples/ada_fixed/ackerman.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

; Function Attrs: uwtable
define dso_local void @_ada_ackerman() #0 {
entry:
  %x = alloca i16, align 2
  store i16 0, ptr %x, align 2, !tbaa !3
  %0 = call i16 @ackerman__af(i16 1, i16 2)
  store i16 %0, ptr %x, align 2, !tbaa !3
  ret void
}

; Function Attrs: uwtable
define internal i16 @ackerman__af(i16 %fp1, i16 %fp2) #0 {
entry:
  %retval = alloca i16, align 2
  %0 = icmp eq i16 %fp1, 0
  br i1 %0, label %1, label %3

1:                                                ; preds = %entry
  %2 = add nsw i16 %fp2, 1
  store i16 %2, ptr %retval, align 2, !tbaa !8
  br label %13

3:                                                ; preds = %entry
  %4 = icmp eq i16 %fp2, 0
  br i1 %4, label %5, label %8

5:                                                ; preds = %3
  %6 = sub nsw i16 %fp1, 1
  %7 = call i16 @ackerman__af(i16 %6, i16 1)
  store i16 %7, ptr %retval, align 2, !tbaa !8
  br label %13

8:                                                ; preds = %3
  %9 = sub nsw i16 %fp1, 1
  %10 = sub nsw i16 %fp2, 1
  %11 = call i16 @ackerman__af(i16 %fp1, i16 %10)
  %12 = call i16 @ackerman__af(i16 %9, i16 %11)
  store i16 %12, ptr %retval, align 2, !tbaa !8
  br label %13

13:                                               ; preds = %8, %5, %1
  %14 = load i16, ptr %retval, align 2, !tbaa !8
  ret i16 %14
}

attributes #0 = { uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!4, !4, i64 0, i64 2}
!4 = !{!5, i64 2, !"short_integer#T0"}
!5 = !{!6, i64 2, !"short_integer#TN"}
!6 = !{!7, i64 2, !"short_integerB#TN"}
!7 = !{!"Ada Root"}
!8 = !{!9, !9, i64 0, i64 2}
!9 = !{!5, i64 2, !"short_integer#T1"}
