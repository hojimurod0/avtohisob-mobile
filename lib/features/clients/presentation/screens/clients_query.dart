import '../../../sales/domain/entities/sale.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../domain/logic/client_filters.dart';

/// Mijozlar ro'yxati (Nasiya yoki Naqd bo'yicha filtrlangan). Naqd — faqat naqd sotuvlar (1 oy va undan ko'p muddat — nasiya).
/// Qidiruv: ism, telefon, mashina nomi yoki davlat raqami, pasport raqami yoki JShShIR.
bool clientMatches(String query, InventoryState inventory, Sale sale) =>
    matchesClientQuery(query: query, sale: sale, car: inventory.carById(sale.carId));
