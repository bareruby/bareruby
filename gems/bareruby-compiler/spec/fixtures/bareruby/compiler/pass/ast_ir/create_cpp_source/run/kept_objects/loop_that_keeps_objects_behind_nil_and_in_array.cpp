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
  int32_t number{};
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
int32_t number_11(::BareRuby::aot::Item_2*);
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
  ::BareRuby::aot::Item_2** element_32{};
  return (element_32 = self_29->at(index_30), (element_32 != nullptr ? static_cast<void>(0) : std::terminate()), *element_32 = value_31, value_31);
}
int32_t number_11(::BareRuby::aot::Item_2* self_33) {
  return self_33->number;
}
int32_t initialize_12(::BareRuby::aot::Item_2* self_34, int32_t number_35) {
  return (self_34->number = number_35);
}
::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3* self_36) {
  return self_36->item;
}
::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3* self_37, ::BareRuby::aot::Item_2* forwarded_38) {
  return (self_37->item = forwarded_38);
}
::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1* self_39) {
  return self_39->box;
}
::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1* self_40, ::BareRuby::aot::Box_3* forwarded_41) {
  return (self_40->box = forwarded_41);
}
::BareRuby::aot::Item_2* best_17() {
  return best_19;
}
::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2* item_42) {
  return (best_19 = item_42);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::Item_2 region_43{};
  ::BareRuby::aot::Item_2 region_44{};
  ::BareRuby::aot::Item_2 region_45{};
  ::BareRuby::aot::Item_2 region_46{};
  ::BareRuby::aot::Item_2 region_47{};
  ::BareRuby::aot::Item_2 region_48{};
  {
    ::BareRuby::aot::Object* self_49{&main_object};
    ::BareRuby::aot::Shelf_1* shelf_50{};
    ::BareRuby::Array<::BareRuby::aot::Item_2*>* items_51{};
    int32_t i_52{};
    ::BareRuby::aot::Item_2* item_53{};
    ::BareRuby::aot::Box_3* box_54{};
    ::BareRuby::aot::Item_2* kept_55{};
    ::BareRuby::aot::Item_2* first_56{};
    ::BareRuby::aot::Item_2* best_57{};
    std::size_t choice_63{};
    ::BareRuby::aot::Box_3* arg_64{};
    std::size_t choice_65{};
    ::BareRuby::aot::Shelf_1 region_58{};
    ::BareRuby::ArrayRegion<::BareRuby::aot::Item_2*, 2> region_59{};
    ::BareRuby::aot::Item_2 region_60{};
    ::BareRuby::aot::Box_3 region_61{};
    ::BareRuby::aot::Box_3 region_62{};
    {
      ::BareRuby::aot::best_19 = nullptr;
    }
    shelf_50 = ::BareRuby::aot::new_6(&region_58);
    items_51 = region_59.assign({nullptr, ::BareRuby::aot::new_7(&region_60, 9)});
    i_52 = 0;
    while (::BareRuby::Integer::less(i_52, 6)) {
      choice_63 = ::BareRuby::moving::unused({{&region_43}, {&region_44}, {&region_45}, {&region_46}, {&region_47}, {&region_48}}, {(shelf_50 != nullptr && shelf_50->box != nullptr ? shelf_50->box->item : nullptr), (items_51 != nullptr && items_51->at(0) != nullptr ? *items_51->at(0) : nullptr), (items_51 != nullptr && items_51->at(1) != nullptr ? *items_51->at(1) : nullptr), kept_55, ::BareRuby::aot::best_19});
      item_53 = ::BareRuby::aot::new_7(::BareRuby::moving::chosen({&region_43, &region_44, &region_45, &region_46, &region_47, &region_48}, choice_63), i_52);
      if (::BareRuby::Integer::same(i_52, 1)) {
        choice_65 = ::BareRuby::moving::unused({{&region_61}, {&region_62}}, {(shelf_50 != nullptr ? shelf_50->box : nullptr)});
        arg_64 = ::BareRuby::aot::new_8(::BareRuby::moving::chosen({&region_61, &region_62}, choice_65));
        ::BareRuby::aot::box_set_16(shelf_50, arg_64);
      }
      box_54 = ::BareRuby::aot::box_15(shelf_50);
      if (((box_54 != nullptr ? static_cast<uint8_t>(::BareRuby::Integer::less(i_52, 3)) : 2)) == 1) {
        ::BareRuby::aot::item_set_14(box_54, item_53);
      }
      if (::BareRuby::Integer::same(i_52, 3)) {
        ::BareRuby::aot::aset_10(items_51, 0, item_53);
      }
      if (::BareRuby::Integer::same(i_52, 4)) {
        ::BareRuby::aot::best_set_18(item_53);
      }
      i_52 = ::BareRuby::Integer::plus(i_52, 1);
    }
    box_54 = ::BareRuby::aot::box_15(shelf_50);
    if (box_54 != nullptr) {
      kept_55 = ::BareRuby::aot::item_13(box_54);
    }
    if (kept_55 != nullptr) {
      ::BareRuby::Object::show(::BareRuby::aot::number_11(kept_55));
    }
    first_56 = ::BareRuby::aot::aref_9(items_51, 0);
    if (first_56 != nullptr) {
      ::BareRuby::Object::show(::BareRuby::aot::number_11(first_56));
    }
    best_57 = ::BareRuby::aot::best_17();
    if (best_57 != nullptr) {
      ::BareRuby::Object::show(::BareRuby::aot::number_11(best_57));
    }
  }
}
