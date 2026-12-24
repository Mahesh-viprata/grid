import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/room.dart';
import '../../domain/usecases/get_rooms_with_beds_usecase.dart';
import '../../domain/usecases/update_bed_status_usecase.dart';

// Events
abstract class BedMatrixEvent extends Equatable {
  const BedMatrixEvent();

  @override
  List<Object?> get props => [];
}

class LoadBedMatrix extends BedMatrixEvent {
  const LoadBedMatrix();
}

class FilterFloor extends BedMatrixEvent {
  final int? floorNumber; // null or 0 means All

  const FilterFloor(this.floorNumber);

  @override
  List<Object?> get props => [floorNumber];
}

class ToggleBedStatus extends BedMatrixEvent {
  final String bedId;
  final String newStatus;

  const ToggleBedStatus({
    required this.bedId,
    required this.newStatus,
  });

  @override
  List<Object?> get props => [bedId, newStatus];
}

// States
abstract class BedMatrixState extends Equatable {
  const BedMatrixState();

  @override
  List<Object?> get props => [];
}

class BedMatrixInitial extends BedMatrixState {
  const BedMatrixInitial();
}

class BedMatrixLoading extends BedMatrixState {
  const BedMatrixLoading();
}

class BedMatrixLoaded extends BedMatrixState {
  final List<Room> allRooms;
  final List<Room> filteredRooms;
  final int? selectedFloor;

  const BedMatrixLoaded({
    required this.allRooms,
    required this.filteredRooms,
    this.selectedFloor,
  });

  @override
  List<Object?> get props => [allRooms, filteredRooms, selectedFloor];
}

class BedMatrixError extends BedMatrixState {
  final String message;

  const BedMatrixError(this.message);

  @override
  List<Object?> get props => [message];
}

// BLoC
class BedMatrixBloc extends Bloc<BedMatrixEvent, BedMatrixState> {
  final GetRoomsWithBedsUseCase getRoomsWithBeds;
  final UpdateBedStatusUseCase updateBedStatus;

  BedMatrixBloc({
    required this.getRoomsWithBeds,
    required this.updateBedStatus,
  }) : super(const BedMatrixInitial()) {
    on<LoadBedMatrix>(_onLoadBedMatrix);
    on<FilterFloor>(_onFilterFloor);
    on<ToggleBedStatus>(_onToggleBedStatus);
  }

  List<Room> _filterRooms(List<Room> rooms, int? floor) {
    if (floor == null || floor == 0) return rooms;
    return rooms.where((r) => r.floorNumber == floor).toList();
  }

  Future<void> _onLoadBedMatrix(
    LoadBedMatrix event,
    Emitter<BedMatrixState> emit,
  ) async {
    emit(const BedMatrixLoading());
    final result = await getRoomsWithBeds(); 
    result.fold(
      (failure) => emit(BedMatrixError(failure.message)),
      (rooms) => emit(BedMatrixLoaded(
        allRooms: rooms,
        filteredRooms: _filterRooms(rooms, null),
        selectedFloor: null,
      )),
    );
  }

  void _onFilterFloor(
    FilterFloor event,
    Emitter<BedMatrixState> emit,
  ) {
    if (state is BedMatrixLoaded) {
      final current = state as BedMatrixLoaded;
      final filtered = _filterRooms(current.allRooms, event.floorNumber);
      emit(BedMatrixLoaded(
        allRooms: current.allRooms,
        filteredRooms: filtered,
        selectedFloor: event.floorNumber,
      ));
    }
  }

  Future<void> _onToggleBedStatus(
    ToggleBedStatus event,
    Emitter<BedMatrixState> emit,
  ) async {
    int? currentFloor;
    if (state is BedMatrixLoaded) {
      currentFloor = (state as BedMatrixLoaded).selectedFloor;
    }

    final updateResult = await updateBedStatus(
      bedId: event.bedId,
      newStatus: event.newStatus,
    );

    await updateResult.fold(
      (failure) async {
        emit(BedMatrixError(failure.message));
      },
      (_) async {
        final roomsResult = await getRoomsWithBeds();
        roomsResult.fold(
          (failure) => emit(BedMatrixError(failure.message)),
          (rooms) => emit(BedMatrixLoaded(
            allRooms: rooms,
            filteredRooms: _filterRooms(rooms, currentFloor),
            selectedFloor: currentFloor,
          )),
        );
      },
    );
  }
}
