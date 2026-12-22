cmake_minimum_required(VERSION 3.16)
project(clautolisp-gui-qt CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTOUIC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Network Widgets)

add_executable(clautolisp-gui-qt
  source/main.cpp
  source/sexp.cpp
  source/sexp.hpp
  source/dialog_window.cpp
  source/dialog_window.hpp
  source/wire.cpp
  source/wire.hpp
  source/opendcl_project.cpp
  source/opendcl_project.hpp
  source/opendcl_form.cpp
  source/opendcl_form.hpp
  source/opendcl_lists.cpp
  source/opendcl_lists.hpp
  source/opendcl_images.cpp
  source/opendcl_images.hpp
  source/opendcl_pictures.cpp
  source/opendcl_pictures.hpp
  source/opendcl_table.cpp
  source/opendcl_table.hpp
  source/opendcl_grid.cpp
  source/opendcl_grid.hpp
  source/opendcl_tree.cpp
  source/opendcl_tree.hpp
  source/opendcl_choices.cpp
  source/opendcl_colors.cpp
  source/opendcl_colors.hpp
  source/opendcl_functions.cpp
  source/opendcl_choices.hpp
  source/opendcl_values.cpp
  source/opendcl_values.hpp
  source/dwg_preview.cpp
  source/dwg_preview.hpp
  source/opendcl_drawings.cpp
  source/opendcl_blocks.cpp
  source/opendcl_blocks.hpp
  source/opendcl_browser.cpp
  source/opendcl_browser.hpp
  source/avi.cpp
  source/opendcl_drag.cpp
  source/opendcl_text.cpp
  source/opendcl_drag.hpp
  source/opendcl_files.cpp
  source/opendcl_files.hpp
  source/opendcl_dialogs.cpp
  source/opendcl_dialogs.hpp
  source/avi.hpp
  source/opendcl_views.cpp
  source/opendcl_views.hpp
  source/slide.cpp
  source/slide.hpp
  source/opendcl_server.cpp
  source/opendcl_server.hpp
  source/player.cpp
  source/player.hpp
)

target_link_libraries(clautolisp-gui-qt PRIVATE
  Qt6::Core
  Qt6::Network
  Qt6::Widgets
)

if(APPLE)
  find_library(APPLICATIONSERVICES_FRAMEWORK ApplicationServices)
  target_link_libraries(clautolisp-gui-qt PRIVATE ${APPLICATIONSERVICES_FRAMEWORK})
endif()

install(TARGETS clautolisp-gui-qt RUNTIME DESTINATION bin)
