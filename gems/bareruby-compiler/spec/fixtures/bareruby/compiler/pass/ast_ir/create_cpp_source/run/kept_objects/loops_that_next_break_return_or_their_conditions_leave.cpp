#include <cstdint>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  int32_t number{};
  ::BareRuby::aot::Node_1* following{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.following);
}
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t number_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t total_6(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
int32_t skipped_7(::BareRuby::aot::Object*);
int32_t broken_8(::BareRuby::aot::Object*);
::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*, int32_t);
int32_t tested_10(::BareRuby::aot::Object*);
int32_t nested_11(::BareRuby::aot::Object*);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_12, int32_t forwarded_13, ::BareRuby::aot::Node_1* forwarded_14) {
  *region_12 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_12, forwarded_13, forwarded_14);
  return region_12;
}
int32_t number_3(::BareRuby::aot::Node_1* self_15) {
  return self_15->number;
}
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_16) {
  return self_16->following;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_17, int32_t number_18, ::BareRuby::aot::Node_1* following_19) {
  self_17->number = number_18;
  return ((::BareRuby::moving::hold(self_17), self_17->following = following_19));
}
int32_t total_6(::BareRuby::aot::Object* self_20, ::BareRuby::aot::Node_1* node_21) {
  int32_t sum_22{};
  int32_t arg_23{};
  int32_t arg_24{};
  sum_22 = 0;
  while (node_21 != nullptr) {
    sum_22 = (arg_23 = ::BareRuby::Integer::plus(sum_22, sum_22), arg_24 = ::BareRuby::aot::number_3(node_21), ::BareRuby::Integer::plus(arg_23, arg_24));
    node_21 = ::BareRuby::aot::following_4(node_21);
  }
  return sum_22;
}
int32_t skipped_7(::BareRuby::aot::Object* self_25) {
  ::BareRuby::moving::Room region_30{};
  ::BareRuby::aot::Node_1* head_26{};
  int32_t i_27{};
  ::BareRuby::aot::Node_1 region_28{};
  ::BareRuby::aot::Node_1 region_29{};
  ::BareRuby::moving::Frame frame_31{&region_28, &region_29, &region_30};
  head_26 = nullptr;
  i_27 = 0;
  while (::BareRuby::Integer::less(i_27, 5)) {
    head_26 = ::BareRuby::aot::new_2(&region_28, i_27, head_26);
    i_27 = ::BareRuby::Integer::plus(i_27, 1);
    if (::BareRuby::Integer::same(i_27, 2)) {
      ::BareRuby::moving::leave({region_30, &region_28, &region_29}, head_26);
      if (region_30.small()) region_30.start = __builtin_alloca(region_30.grow());
      ::BareRuby::moving::receive(region_30, head_26);
      ::BareRuby::moving::forget(&region_28);
      ::BareRuby::moving::forget(&region_29);
      continue;
    }
    head_26 = ::BareRuby::aot::new_2(&region_29, 1, head_26);
    ::BareRuby::moving::leave({region_30, &region_28, &region_29}, head_26);
    if (region_30.small()) region_30.start = __builtin_alloca(region_30.grow());
    ::BareRuby::moving::receive(region_30, head_26);
    ::BareRuby::moving::forget(&region_28);
    ::BareRuby::moving::forget(&region_29);
  }
  return ::BareRuby::aot::total_6(self_25, head_26);
}
int32_t broken_8(::BareRuby::aot::Object* self_32) {
  ::BareRuby::moving::Room region_38{};
  ::BareRuby::aot::Node_1* head_33{};
  int32_t i_34{};
  ::BareRuby::aot::Node_1* found_35{};
  ::BareRuby::aot::Node_1 region_36{};
  ::BareRuby::aot::Node_1 region_37{};
  int32_t arg_39{};
  int32_t arg_40{};
  ::BareRuby::moving::Frame frame_41{&region_36, &region_37, &region_38};
  head_33 = nullptr;
  i_34 = 0;
  while (true) {
    if (!(::BareRuby::Integer::less(i_34, 5))) {
      found_35 = nullptr;
      break;
    }
    head_33 = ::BareRuby::aot::new_2(&region_37, i_34, head_33);
    if (::BareRuby::Integer::same(i_34, 3)) {
      found_35 = ::BareRuby::aot::new_2(&region_36, 3, head_33);
      ::BareRuby::moving::leave({region_38, &region_37}, found_35, head_33);
      if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
      ::BareRuby::moving::receive(region_38, found_35, head_33);
      ::BareRuby::moving::forget(&region_37);
      break;
    }
    i_34 = ::BareRuby::Integer::plus(i_34, 1);
    ::BareRuby::moving::leave({region_38, &region_37}, head_33);
    if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
    ::BareRuby::moving::receive(region_38, head_33);
    ::BareRuby::moving::forget(&region_37);
  }
  return (arg_39 = ::BareRuby::aot::total_6(self_32, found_35), arg_40 = ::BareRuby::aot::total_6(self_32, head_33), ::BareRuby::Integer::plus(arg_39, arg_40));
}
::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object* self_42, ::BareRuby::aot::Node_1* region_43, int32_t limit_44) {
  ::BareRuby::moving::Room region_50{};
  ::BareRuby::aot::Node_1* head_45{};
  int32_t i_46{};
  ::BareRuby::aot::Node_1* value_47{};
  ::BareRuby::aot::Node_1 region_48{};
  ::BareRuby::aot::Node_1* value_49{};
  ::BareRuby::moving::Frame frame_51{&region_48, &region_50};
  head_45 = nullptr;
  i_46 = 0;
  while (::BareRuby::Integer::less(i_46, 5)) {
    head_45 = ::BareRuby::aot::new_2(&region_48, i_46, head_45);
    if (::BareRuby::Integer::same(i_46, limit_44)) {
      value_49 = ::BareRuby::aot::new_2(region_43, 4, head_45);
      ::BareRuby::moving::leave({region_50, &region_48}, value_49);
      return value_49;
    }
    i_46 = ::BareRuby::Integer::plus(i_46, 1);
    ::BareRuby::moving::leave({region_50, &region_48}, head_45);
    if (region_50.small()) region_50.start = __builtin_alloca(region_50.grow());
    ::BareRuby::moving::receive(region_50, head_45);
    ::BareRuby::moving::forget(&region_48);
  }
  value_47 = head_45;
  ::BareRuby::moving::leave({region_50}, value_47);
  return value_47;
}
int32_t tested_10(::BareRuby::aot::Object* self_52) {
  ::BareRuby::moving::Room region_57{};
  ::BareRuby::aot::Node_1* head_53{};
  int32_t i_54{};
  ::BareRuby::aot::Node_1 region_55{};
  ::BareRuby::aot::Node_1 region_56{};
  ::BareRuby::moving::Frame frame_58{&region_55, &region_56, &region_57};
  head_53 = nullptr;
  i_54 = 0;
  while (true) {
    if (!(::BareRuby::Integer::less(::BareRuby::aot::total_6(self_52, (head_53 = ::BareRuby::aot::new_2(&region_55, i_54, head_53))), 40))) {
      ::BareRuby::moving::leave({region_57, &region_55}, head_53);
      if (region_57.small()) region_57.start = __builtin_alloca(region_57.grow());
      ::BareRuby::moving::receive(region_57, head_53);
      ::BareRuby::moving::forget(&region_55);
      break;
    }
    head_53 = ::BareRuby::aot::new_2(&region_56, 1, head_53);
    i_54 = ::BareRuby::Integer::plus(i_54, 1);
    ::BareRuby::moving::leave({region_57, &region_55, &region_56}, head_53);
    if (region_57.small()) region_57.start = __builtin_alloca(region_57.grow());
    ::BareRuby::moving::receive(region_57, head_53);
    ::BareRuby::moving::forget(&region_55);
    ::BareRuby::moving::forget(&region_56);
  }
  return ::BareRuby::aot::total_6(self_52, head_53);
}
int32_t nested_11(::BareRuby::aot::Object* self_59) {
  ::BareRuby::moving::Room region_67{};
  ::BareRuby::moving::Room region_69{};
  ::BareRuby::aot::Node_1* rows_60{};
  int32_t i_61{};
  ::BareRuby::aot::Node_1* row_62{};
  int32_t j_63{};
  ::BareRuby::aot::Node_1 region_64{};
  ::BareRuby::aot::Node_1 region_65{};
  ::BareRuby::aot::Node_1 region_66{};
  int32_t arg_68{};
  ::BareRuby::moving::Frame frame_70{&region_64, &region_65, &region_66, &region_67, &region_69};
  rows_60 = nullptr;
  i_61 = 0;
  while (::BareRuby::Integer::less(i_61, 3)) {
    row_62 = nullptr;
    j_63 = 0;
    while (::BareRuby::Integer::less(j_63, 3)) {
      row_62 = ::BareRuby::aot::new_2(&region_65, j_63, row_62);
      if (::BareRuby::Integer::same(j_63, i_61)) {
        rows_60 = ::BareRuby::aot::new_2(&region_66, i_61, rows_60);
      }
      j_63 = ::BareRuby::Integer::plus(j_63, 1);
      ::BareRuby::moving::leave({region_67, &region_65, &region_66}, row_62, rows_60);
      if (region_67.small()) region_67.start = __builtin_alloca(region_67.grow());
      ::BareRuby::moving::receive(region_67, row_62, rows_60);
      ::BareRuby::moving::forget(&region_65);
      ::BareRuby::moving::forget(&region_66);
    }
    rows_60 = (arg_68 = ::BareRuby::aot::total_6(self_59, row_62), ::BareRuby::aot::new_2(&region_64, arg_68, rows_60));
    i_61 = ::BareRuby::Integer::plus(i_61, 1);
    ::BareRuby::moving::leave({region_69, &region_64, region_67}, rows_60);
    if (region_69.small()) region_69.start = __builtin_alloca(region_69.grow());
    ::BareRuby::moving::receive(region_69, rows_60);
    ::BareRuby::moving::forget(&region_64);
  }
  return ::BareRuby::aot::total_6(self_59, rows_60);
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_76{};
    ::BareRuby::moving::Room region_81{};
    ::BareRuby::aot::Object* self_71{&main_object};
    int32_t arg_72{};
    ::BareRuby::aot::Node_1* arg_73{};
    ::BareRuby::aot::Node_1 region_74{};
    ::BareRuby::aot::Node_1* received_75{};
    int32_t arg_77{};
    ::BareRuby::aot::Node_1* arg_78{};
    ::BareRuby::aot::Node_1 region_79{};
    ::BareRuby::aot::Node_1* received_80{};
    ::BareRuby::Object::show(::BareRuby::aot::skipped_7(self_71));
    ::BareRuby::Object::show(::BareRuby::aot::broken_8(self_71));
    received_75 = ::BareRuby::aot::returned_9(self_71, &region_74, 2);
    if (region_76.small()) region_76.start = __builtin_alloca(region_76.grow());
    ::BareRuby::moving::receive(region_76, received_75);
    arg_73 = received_75;
    arg_72 = ::BareRuby::aot::total_6(self_71, arg_73);
    ::BareRuby::Object::show(arg_72);
    received_80 = ::BareRuby::aot::returned_9(self_71, &region_79, 7);
    if (region_81.small()) region_81.start = __builtin_alloca(region_81.grow());
    ::BareRuby::moving::receive(region_81, received_80);
    arg_78 = received_80;
    arg_77 = ::BareRuby::aot::total_6(self_71, arg_78);
    ::BareRuby::Object::show(arg_77);
    ::BareRuby::Object::show(::BareRuby::aot::tested_10(self_71));
    ::BareRuby::Object::show(::BareRuby::aot::nested_11(self_71));
  }
}
