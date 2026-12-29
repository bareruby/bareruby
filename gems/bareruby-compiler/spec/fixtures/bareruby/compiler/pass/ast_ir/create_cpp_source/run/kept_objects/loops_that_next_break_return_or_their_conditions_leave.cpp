#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> number{};
  ::BareRuby::aot::Node_1* following{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.following);
}
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t total_6(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
int32_t skipped_7(::BareRuby::aot::Object*);
int32_t broken_8(::BareRuby::aot::Object*);
::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*, int32_t);
int32_t tested_10(::BareRuby::aot::Object*);
int32_t nested_11(::BareRuby::aot::Object*);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_12, int32_t forwarded_13, ::BareRuby::aot::Node_1* forwarded_14) {
  int32_t arg_15{};
  ::BareRuby::aot::Node_1* arg_16{};
  arg_15 = forwarded_13;
  arg_16 = forwarded_14;
  *region_12 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_12, arg_15, arg_16);
  return region_12;
}
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_17) {
  return self_17->number;
}
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_18) {
  return self_18->following;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_19, int32_t number_20, ::BareRuby::aot::Node_1* following_21) {
  self_19->number = ::BareRuby::Nilable<int32_t>{true, number_20};
  return ((::BareRuby::moving::hold(self_19), self_19->following = following_21));
}
int32_t total_6(::BareRuby::aot::Object* self_22, ::BareRuby::aot::Node_1* node_23) {
  int32_t sum_24{};
  int32_t arg_25{};
  int32_t arg_26{};
  int32_t arg_27{};
  ::BareRuby::Nilable<int32_t> arg_28{};
  sum_24 = 0;
  while (node_23 != nullptr) {
    sum_24 = (arg_27 = (arg_25 = sum_24, arg_26 = sum_24, ::BareRuby::Integer::plus(arg_25, arg_26)), arg_28 = ::BareRuby::aot::number_3(node_23), (arg_28.present ? ::BareRuby::Integer::plus(arg_27, arg_28.value) : (std::terminate(), int32_t{})));
    node_23 = ::BareRuby::aot::following_4(node_23);
  }
  return sum_24;
}
int32_t skipped_7(::BareRuby::aot::Object* self_29) {
  ::BareRuby::moving::Room region_36{};
  ::BareRuby::aot::Node_1* head_30{};
  int32_t i_31{};
  ::BareRuby::aot::Node_1 region_32{};
  ::BareRuby::aot::Node_1 region_33{};
  int32_t arg_34{};
  ::BareRuby::aot::Node_1* arg_35{};
  ::BareRuby::moving::Frame frame_37{{&region_32, &region_33}, {&region_36}};
  head_30 = nullptr;
  i_31 = 0;
  while (::BareRuby::Integer::less(i_31, 5)) {
    head_30 = (arg_34 = i_31, arg_35 = head_30, ::BareRuby::aot::new_2(&region_32, arg_34, arg_35));
    i_31 = ::BareRuby::Integer::plus(i_31, 1);
    if (::BareRuby::Integer::same(i_31, 2)) {
      ::BareRuby::moving::leave({region_36, &region_32, &region_33}, head_30);
      if (region_36.small()) region_36.start = __builtin_alloca(region_36.grow());
      ::BareRuby::moving::receive(region_36, head_30);
      ::BareRuby::moving::forget(&region_32);
      ::BareRuby::moving::forget(&region_33);
      continue;
    }
    head_30 = ::BareRuby::aot::new_2(&region_33, 1, head_30);
    ::BareRuby::moving::leave({region_36, &region_32, &region_33}, head_30);
    if (region_36.small()) region_36.start = __builtin_alloca(region_36.grow());
    ::BareRuby::moving::receive(region_36, head_30);
    ::BareRuby::moving::forget(&region_32);
    ::BareRuby::moving::forget(&region_33);
  }
  return ::BareRuby::aot::total_6(self_29, head_30);
}
int32_t broken_8(::BareRuby::aot::Object* self_38) {
  ::BareRuby::moving::Room region_46{};
  ::BareRuby::aot::Node_1* head_39{};
  int32_t i_40{};
  ::BareRuby::aot::Node_1* found_41{};
  ::BareRuby::aot::Node_1 region_42{};
  ::BareRuby::aot::Node_1 region_43{};
  int32_t arg_44{};
  ::BareRuby::aot::Node_1* arg_45{};
  int32_t arg_47{};
  int32_t arg_48{};
  ::BareRuby::moving::Frame frame_49{{&region_42, &region_43}, {&region_46}};
  head_39 = nullptr;
  i_40 = 0;
  while (true) {
    if (!(::BareRuby::Integer::less(i_40, 5))) {
      found_41 = nullptr;
      break;
    }
    head_39 = (arg_44 = i_40, arg_45 = head_39, ::BareRuby::aot::new_2(&region_43, arg_44, arg_45));
    if (::BareRuby::Integer::same(i_40, 3)) {
      found_41 = ::BareRuby::aot::new_2(&region_42, 3, head_39);
      ::BareRuby::moving::leave({region_46, &region_43}, found_41, head_39);
      if (region_46.small()) region_46.start = __builtin_alloca(region_46.grow());
      ::BareRuby::moving::receive(region_46, found_41, head_39);
      ::BareRuby::moving::forget(&region_43);
      break;
    }
    i_40 = ::BareRuby::Integer::plus(i_40, 1);
    ::BareRuby::moving::leave({region_46, &region_43}, head_39);
    if (region_46.small()) region_46.start = __builtin_alloca(region_46.grow());
    ::BareRuby::moving::receive(region_46, head_39);
    ::BareRuby::moving::forget(&region_43);
  }
  return (arg_47 = ::BareRuby::aot::total_6(self_38, found_41), arg_48 = ::BareRuby::aot::total_6(self_38, head_39), ::BareRuby::Integer::plus(arg_47, arg_48));
}
::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object* self_50, ::BareRuby::aot::Node_1* region_51, int32_t limit_52) {
  ::BareRuby::moving::Room region_62{};
  ::BareRuby::aot::Node_1* head_53{};
  int32_t i_54{};
  ::BareRuby::aot::Node_1* value_55{};
  ::BareRuby::aot::Node_1 region_56{};
  int32_t arg_57{};
  ::BareRuby::aot::Node_1* arg_58{};
  int32_t arg_59{};
  int32_t arg_60{};
  ::BareRuby::aot::Node_1* value_61{};
  ::BareRuby::moving::Frame frame_63{{&region_56}, {&region_62}};
  head_53 = nullptr;
  i_54 = 0;
  while (::BareRuby::Integer::less(i_54, 5)) {
    head_53 = (arg_57 = i_54, arg_58 = head_53, ::BareRuby::aot::new_2(&region_56, arg_57, arg_58));
    if ((arg_59 = i_54, arg_60 = limit_52, ::BareRuby::Integer::same(arg_59, arg_60))) {
      value_61 = ::BareRuby::aot::new_2(region_51, 4, head_53);
      ::BareRuby::moving::leave({region_62, &region_56}, value_61);
      return value_61;
    }
    i_54 = ::BareRuby::Integer::plus(i_54, 1);
    ::BareRuby::moving::leave({region_62, &region_56}, head_53);
    if (region_62.small()) region_62.start = __builtin_alloca(region_62.grow());
    ::BareRuby::moving::receive(region_62, head_53);
    ::BareRuby::moving::forget(&region_56);
  }
  value_55 = head_53;
  ::BareRuby::moving::leave({region_62}, value_55);
  return value_55;
}
int32_t tested_10(::BareRuby::aot::Object* self_64) {
  ::BareRuby::moving::Room region_71{};
  ::BareRuby::aot::Node_1* head_65{};
  int32_t i_66{};
  int32_t arg_67{};
  ::BareRuby::aot::Node_1* arg_68{};
  ::BareRuby::aot::Node_1 region_69{};
  ::BareRuby::aot::Node_1 region_70{};
  ::BareRuby::moving::Frame frame_72{{&region_69, &region_70}, {&region_71}};
  head_65 = nullptr;
  i_66 = 0;
  while (true) {
    if (!(::BareRuby::Integer::less(::BareRuby::aot::total_6(self_64, (head_65 = (arg_67 = i_66, arg_68 = head_65, ::BareRuby::aot::new_2(&region_69, arg_67, arg_68)))), 40))) {
      ::BareRuby::moving::leave({region_71, &region_69}, head_65);
      if (region_71.small()) region_71.start = __builtin_alloca(region_71.grow());
      ::BareRuby::moving::receive(region_71, head_65);
      ::BareRuby::moving::forget(&region_69);
      break;
    }
    head_65 = ::BareRuby::aot::new_2(&region_70, 1, head_65);
    i_66 = ::BareRuby::Integer::plus(i_66, 1);
    ::BareRuby::moving::leave({region_71, &region_69, &region_70}, head_65);
    if (region_71.small()) region_71.start = __builtin_alloca(region_71.grow());
    ::BareRuby::moving::receive(region_71, head_65);
    ::BareRuby::moving::forget(&region_69);
    ::BareRuby::moving::forget(&region_70);
  }
  return ::BareRuby::aot::total_6(self_64, head_65);
}
int32_t nested_11(::BareRuby::aot::Object* self_73) {
  ::BareRuby::moving::Room region_87{};
  ::BareRuby::moving::Room region_90{};
  ::BareRuby::aot::Node_1* rows_74{};
  int32_t i_75{};
  ::BareRuby::aot::Node_1* row_76{};
  int32_t j_77{};
  ::BareRuby::aot::Node_1 region_78{};
  ::BareRuby::aot::Node_1 region_79{};
  ::BareRuby::aot::Node_1 region_80{};
  int32_t arg_81{};
  ::BareRuby::aot::Node_1* arg_82{};
  int32_t arg_83{};
  int32_t arg_84{};
  int32_t arg_85{};
  ::BareRuby::aot::Node_1* arg_86{};
  int32_t arg_88{};
  ::BareRuby::aot::Node_1* arg_89{};
  ::BareRuby::moving::Frame frame_91{{&region_78, &region_79, &region_80}, {&region_87, &region_90}};
  rows_74 = nullptr;
  i_75 = 0;
  while (::BareRuby::Integer::less(i_75, 3)) {
    row_76 = nullptr;
    j_77 = 0;
    while (::BareRuby::Integer::less(j_77, 3)) {
      row_76 = (arg_81 = j_77, arg_82 = row_76, ::BareRuby::aot::new_2(&region_79, arg_81, arg_82));
      if ((arg_83 = j_77, arg_84 = i_75, ::BareRuby::Integer::same(arg_83, arg_84))) {
        rows_74 = (arg_85 = i_75, arg_86 = rows_74, ::BareRuby::aot::new_2(&region_80, arg_85, arg_86));
      }
      j_77 = ::BareRuby::Integer::plus(j_77, 1);
      ::BareRuby::moving::leave({region_87, &region_79, &region_80}, row_76, rows_74);
      if (region_87.small()) region_87.start = __builtin_alloca(region_87.grow());
      ::BareRuby::moving::receive(region_87, row_76, rows_74);
      ::BareRuby::moving::forget(&region_79);
      ::BareRuby::moving::forget(&region_80);
    }
    rows_74 = (arg_88 = ::BareRuby::aot::total_6(self_73, row_76), arg_89 = rows_74, ::BareRuby::aot::new_2(&region_78, arg_88, arg_89));
    i_75 = ::BareRuby::Integer::plus(i_75, 1);
    ::BareRuby::moving::leave({region_90, &region_78, region_87}, rows_74);
    if (region_90.small()) region_90.start = __builtin_alloca(region_90.grow());
    ::BareRuby::moving::receive(region_90, rows_74);
    ::BareRuby::moving::forget(&region_78);
  }
  return ::BareRuby::aot::total_6(self_73, rows_74);
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_97{};
    ::BareRuby::moving::Room region_102{};
    ::BareRuby::aot::Object* self_92{&main_object};
    int32_t arg_93{};
    ::BareRuby::aot::Node_1* arg_94{};
    ::BareRuby::aot::Node_1 region_95{};
    ::BareRuby::aot::Node_1* received_96{};
    int32_t arg_98{};
    ::BareRuby::aot::Node_1* arg_99{};
    ::BareRuby::aot::Node_1 region_100{};
    ::BareRuby::aot::Node_1* received_101{};
    ::BareRuby::Object::show(::BareRuby::aot::skipped_7(self_92));
    ::BareRuby::Object::show(::BareRuby::aot::broken_8(self_92));
    received_96 = ::BareRuby::aot::returned_9(self_92, &region_95, 2);
    if (region_97.small()) region_97.start = __builtin_alloca(region_97.grow());
    ::BareRuby::moving::receive(region_97, received_96);
    arg_94 = received_96;
    arg_93 = ::BareRuby::aot::total_6(self_92, arg_94);
    ::BareRuby::Object::show(arg_93);
    received_101 = ::BareRuby::aot::returned_9(self_92, &region_100, 7);
    if (region_102.small()) region_102.start = __builtin_alloca(region_102.grow());
    ::BareRuby::moving::receive(region_102, received_101);
    arg_99 = received_101;
    arg_98 = ::BareRuby::aot::total_6(self_92, arg_99);
    ::BareRuby::Object::show(arg_98);
    ::BareRuby::Object::show(::BareRuby::aot::tested_10(self_92));
    ::BareRuby::Object::show(::BareRuby::aot::nested_11(self_92));
  }
}
