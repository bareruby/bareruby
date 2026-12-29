#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "array.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Shelf_1;
struct Item_2;
struct Box_3;
struct Object {};
struct Shelf_1 {
  ::BareRuby::aot::Box_3* box{};
};
struct Item_2 {
  ::BareRuby::Nilable<int32_t> number{};
};
struct Box_3 {
  ::BareRuby::aot::Item_2* item{};
};
::BareRuby::aot::Item_2* best_19{};
void initialize_4(::BareRuby::aot::Shelf_1*);
void initialize_5(::BareRuby::aot::Box_3*);
::BareRuby::aot::Shelf_1* new_6(::BareRuby::aot::Shelf_1*);
::BareRuby::aot::Item_2* new_7(::BareRuby::aot::Item_2*, int32_t);
::BareRuby::aot::Box_3* new_8(::BareRuby::aot::Box_3*);
::BareRuby::aot::Item_2* aref_9(::BareRuby::Array<::BareRuby::aot::Item_2*>*, int32_t);
::BareRuby::aot::Item_2* aset_10(::BareRuby::Array<::BareRuby::aot::Item_2*>*, int32_t, ::BareRuby::aot::Item_2*);
::BareRuby::Nilable<int32_t> number_11(::BareRuby::aot::Item_2*);
int32_t initialize_12(::BareRuby::aot::Item_2*, int32_t);
::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3*);
::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3*, ::BareRuby::aot::Item_2*);
::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1*);
::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1*, ::BareRuby::aot::Box_3*);
::BareRuby::aot::Item_2* best_17();
::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2*);
void initialize_4(::BareRuby::aot::Shelf_1* self_20) {
}
void initialize_5(::BareRuby::aot::Box_3* self_21) {
}
::BareRuby::aot::Shelf_1* new_6(::BareRuby::aot::Shelf_1* region_22) {
  *region_22 = ::BareRuby::aot::Shelf_1{};
  ::BareRuby::aot::initialize_4(region_22);
  return region_22;
}
::BareRuby::aot::Item_2* new_7(::BareRuby::aot::Item_2* region_23, int32_t forwarded_24) {
  *region_23 = ::BareRuby::aot::Item_2{};
  ::BareRuby::aot::initialize_12(region_23, forwarded_24);
  return region_23;
}
::BareRuby::aot::Box_3* new_8(::BareRuby::aot::Box_3* region_25) {
  *region_25 = ::BareRuby::aot::Box_3{};
  ::BareRuby::aot::initialize_5(region_25);
  return region_25;
}
::BareRuby::aot::Item_2* aref_9(::BareRuby::Array<::BareRuby::aot::Item_2*>* self_26, int32_t index_27) {
  ::BareRuby::aot::Item_2** element_28{};
  return (element_28 = self_26->at(index_27), element_28 != nullptr ? *element_28 : nullptr);
}
::BareRuby::aot::Item_2* aset_10(::BareRuby::Array<::BareRuby::aot::Item_2*>* self_29, int32_t index_30, ::BareRuby::aot::Item_2* value_31) {
  int32_t arg_32{};
  ::BareRuby::aot::Item_2* arg_33{};
  ::BareRuby::aot::Item_2** element_34{};
  return (arg_32 = index_30, arg_33 = value_31, element_34 = self_29->at(arg_32), (element_34 != nullptr ? static_cast<void>(0) : std::terminate()), *element_34 = arg_33, arg_33);
}
::BareRuby::Nilable<int32_t> number_11(::BareRuby::aot::Item_2* self_35) {
  return self_35->number;
}
int32_t initialize_12(::BareRuby::aot::Item_2* self_36, int32_t number_37) {
  return (self_36->number = ::BareRuby::Nilable<int32_t>{true, number_37}).value;
}
::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3* self_38) {
  return self_38->item;
}
::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3* self_39, ::BareRuby::aot::Item_2* forwarded_40) {
  return (self_39->item = forwarded_40);
}
::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1* self_41) {
  return self_41->box;
}
::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1* self_42, ::BareRuby::aot::Box_3* forwarded_43) {
  return (self_42->box = forwarded_43);
}
::BareRuby::aot::Item_2* best_17() {
  return best_19;
}
::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2* item_44) {
  return (best_19 = item_44);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::Item_2 region_45{};
  ::BareRuby::aot::Item_2 region_46{};
  ::BareRuby::aot::Item_2 region_47{};
  ::BareRuby::aot::Item_2 region_48{};
  ::BareRuby::aot::Item_2 region_49{};
  ::BareRuby::aot::Item_2 region_50{};
  {
    ::BareRuby::aot::Object* self_51{&main_object};
    ::BareRuby::aot::Shelf_1* shelf_52{};
    ::BareRuby::Array<::BareRuby::aot::Item_2*>* items_53{};
    int32_t i_54{};
    ::BareRuby::aot::Item_2* item_55{};
    ::BareRuby::aot::Box_3* box_56{};
    ::BareRuby::aot::Item_2* kept_57{};
    ::BareRuby::aot::Item_2* first_58{};
    ::BareRuby::aot::Item_2* best_59{};
    int32_t arg_65{};
    std::size_t choice_66{};
    ::BareRuby::aot::Shelf_1* arg_67{};
    ::BareRuby::aot::Box_3* arg_68{};
    std::size_t choice_69{};
    ::BareRuby::aot::Box_3* arg_70{};
    ::BareRuby::aot::Item_2* arg_71{};
    ::BareRuby::Array<::BareRuby::aot::Item_2*>* arg_72{};
    ::BareRuby::aot::Item_2* arg_73{};
    ::BareRuby::Nilable<int32_t> arg_74{};
    ::BareRuby::Nilable<int32_t> arg_75{};
    ::BareRuby::Nilable<int32_t> arg_76{};
    ::BareRuby::aot::Shelf_1 region_60{};
    ::BareRuby::ArrayRegion<::BareRuby::aot::Item_2*, 2> region_61{};
    ::BareRuby::aot::Item_2 region_62{};
    ::BareRuby::aot::Box_3 region_63{};
    ::BareRuby::aot::Box_3 region_64{};
    {
      ::BareRuby::aot::best_19 = nullptr;
    }
    shelf_52 = ::BareRuby::aot::new_6(&region_60);
    items_53 = region_61.assign({nullptr, ::BareRuby::aot::new_7(&region_62, 9)});
    i_54 = 0;
    while (::BareRuby::Integer::less(i_54, 6)) {
      arg_65 = i_54;
      choice_66 = ::BareRuby::moving::unused({{&region_45}, {&region_46}, {&region_47}, {&region_48}, {&region_49}, {&region_50}}, {(shelf_52 != nullptr && shelf_52->box != nullptr ? shelf_52->box->item : nullptr), (items_53 != nullptr && items_53->at(0) != nullptr ? *items_53->at(0) : nullptr), (items_53 != nullptr && items_53->at(1) != nullptr ? *items_53->at(1) : nullptr), kept_57, ::BareRuby::aot::best_19});
      item_55 = ::BareRuby::aot::new_7(::BareRuby::moving::chosen({&region_45, &region_46, &region_47, &region_48, &region_49, &region_50}, choice_66), arg_65);
      if (::BareRuby::Integer::same(i_54, 1)) {
        arg_67 = shelf_52;
        choice_69 = ::BareRuby::moving::unused({{&region_63}, {&region_64}}, {(shelf_52 != nullptr ? shelf_52->box : nullptr)});
        arg_68 = ::BareRuby::aot::new_8(::BareRuby::moving::chosen({&region_63, &region_64}, choice_69));
        ::BareRuby::aot::box_set_16(arg_67, arg_68);
      }
      box_56 = ::BareRuby::aot::box_15(shelf_52);
      if (((box_56 != nullptr ? static_cast<uint8_t>(::BareRuby::Integer::less(i_54, 3)) : 2)) == 1) {
        (arg_70 = box_56, arg_71 = item_55, ::BareRuby::aot::item_set_14(arg_70, arg_71));
      }
      if (::BareRuby::Integer::same(i_54, 3)) {
        (arg_72 = items_53, arg_73 = item_55, ::BareRuby::aot::aset_10(arg_72, 0, arg_73));
      }
      if (::BareRuby::Integer::same(i_54, 4)) {
        ::BareRuby::aot::best_set_18(item_55);
      }
      i_54 = ::BareRuby::Integer::plus(i_54, 1);
    }
    box_56 = ::BareRuby::aot::box_15(shelf_52);
    if (box_56 != nullptr) {
      kept_57 = ::BareRuby::aot::item_13(box_56);
    }
    if (kept_57 != nullptr) {
      (arg_74 = ::BareRuby::aot::number_11(kept_57), (arg_74.present ? static_cast<void>(::BareRuby::Object::show(arg_74.value)) : std::terminate()));
    }
    first_58 = ::BareRuby::aot::aref_9(items_53, 0);
    if (first_58 != nullptr) {
      (arg_75 = ::BareRuby::aot::number_11(first_58), (arg_75.present ? static_cast<void>(::BareRuby::Object::show(arg_75.value)) : std::terminate()));
    }
    best_59 = ::BareRuby::aot::best_17();
    if (best_59 != nullptr) {
      (arg_76 = ::BareRuby::aot::number_11(best_59), (arg_76.present ? static_cast<void>(::BareRuby::Object::show(arg_76.value)) : std::terminate()));
    }
  }
}
