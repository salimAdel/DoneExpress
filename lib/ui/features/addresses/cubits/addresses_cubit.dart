import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/models/address_model.dart';
import '../../../../data/models/branch_model.dart';

class AddressesState {
  final List<CustomerAddressModel> addresses;
  final AllowedBranchesModel? branches;
  final bool isLoading;
  final String? errorMessage;

  const AddressesState({
    this.addresses = const [],
    this.branches,
    this.isLoading = false,
    this.errorMessage,
  });

  AddressesState copyWith({
    List<CustomerAddressModel>? addresses,
    AllowedBranchesModel? branches,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AddressesState(
      addresses: addresses ?? this.addresses,
      branches: branches ?? this.branches,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AddressesCubit extends Cubit<AddressesState> {
  final MetadataRepository _metadataRepository;

  AddressesCubit({required MetadataRepository metadataRepository})
      : _metadataRepository = metadataRepository,
        super(const AddressesState());

  List<CustomerAddressModel> get addresses => state.addresses;
  AllowedBranchesModel? get branches => state.branches;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;

  Future<void> loadAddresses() async {
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final list = await _metadataRepository.getAddresses();
      final branches = await _metadataRepository.getBranches();
      emit(state.copyWith(
        addresses: list,
        branches: branches,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  Future<bool> createAddress({
    required String name,
    required String phone,
    required String street,
    required String city,
    int? branchId,
    bool isDefault = false,
  }) async {
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final newAddr = await _metadataRepository.createAddress({
        'name': name,
        'phone': phone,
        'street': street,
        'city': city,
        'branch_id': branchId,
        'is_default': isDefault,
      });
      final updated = [newAddr, ...state.addresses];
      emit(state.copyWith(addresses: updated, isLoading: false, clearError: true));
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> deleteAddress(int id) async {
    if (state.isLoading) return false;
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      await _metadataRepository.deleteAddress(id);
      final updated = state.addresses.where((a) => a.id != id).toList();
      emit(state.copyWith(addresses: updated, isLoading: false, clearError: true));
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }
}

typedef AddressesViewModel = AddressesCubit;
