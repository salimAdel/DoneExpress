import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../ui/shared/shell/main_scaffold.dart';
import '../../ui/shared/shell/courier_scaffold.dart';
import '../../ui/features/auth/views/login_view.dart';
import '../../ui/features/auth/views/signup_view.dart';
import '../../ui/features/dashboard/views/dashboard_view.dart';
import '../../ui/features/shipments/views/shipments_list_view.dart';
import '../../ui/features/shipments/views/shipment_details_view.dart';
import '../../ui/features/new_shipment/views/new_shipment_wizard_view.dart';
import '../../ui/features/new_shipment/views/import_shipment_wizard_view.dart';
import '../../ui/features/new_shipment/views/consolidate_shipments_view.dart';
import '../../ui/features/tracking/views/tracking_view.dart';
import '../../ui/features/calculator/views/calculator_view.dart';
import '../../ui/features/contract/views/contract_view.dart';
import '../../ui/features/addresses/views/addresses_view.dart';
import '../../ui/features/settings/views/settings_view.dart';
import '../../ui/features/auth/view_models/auth_view_model.dart';
import '../../ui/features/operations/views/operations_hub_view.dart';
import '../../ui/features/operations/views/receiving_view.dart';
import '../../ui/features/operations/views/trips_list_view.dart';
import '../../ui/features/operations/views/trip_details_view.dart';
import '../../ui/features/operations/views/branch_delivery_view.dart';
import '../../ui/features/operations/views/courier_deliveries_view.dart';
import '../../ui/features/operations/views/custody_view.dart';
import '../../ui/features/operations/views/shipment_lookup_view.dart';
import '../../ui/features/splash/views/splash_video_view.dart';
import '../../ui/features/update/views/force_update_view.dart';
import '../services/app_update_service.dart';
import '../../ui/features/auth/cubits/auth_cubit.dart';
import 'go_router_refresh_stream.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
GlobalKey<NavigatorState> get _rootNavigatorKey => rootNavigatorKey;

GoRouter createRouter(AuthCubit authCubit) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: authCubit.state.isAuthenticated ? authCubit.state.homeRoute : '/login',
    refreshListenable: GoRouterRefreshStream(authCubit.stream),
    redirect: (context, state) {
      final isSplash = state.matchedLocation == '/splash';
      if (isSplash) {
        return null;
      }
      final isForceUpdate = state.matchedLocation == '/force-update';
      if (isForceUpdate) {
        return null;
      }

      final isAuthenticated = authCubit.state.isAuthenticated;
      final isAuthRoute = state.matchedLocation == '/login' || state.matchedLocation == '/signup';

      if (!isAuthenticated && !isAuthRoute) {
        return '/login';
      }
      if (isAuthenticated && isAuthRoute) {
        return authCubit.state.homeRoute;
      }
      if (isAuthenticated) {
        if (authCubit.state.isCourier) {
          const disallowedForCourier = [
            '/dashboard',
            '/shipments',
            '/new-shipment',
            '/tracking',
            '/calculator',
            '/contract',
            '/addresses',
            '/ops/hub',
            '/ops/trips',
            '/ops/deliver',
            '/ops/receive',
            '/ops/settings',
            '/ops/lookup',
            '/ops/shipments',
            '/ops/new-shipment',
          ];
          if (disallowedForCourier.any((prefix) =>
              state.matchedLocation == prefix ||
              state.matchedLocation.startsWith('$prefix/'))) {
            return '/courier/deliveries';
          }
        } else if (authCubit.state.isEmployee) {
          const customerOnlyPrefixes = [
            '/dashboard',
            '/shipments',
            '/new-shipment',
            '/tracking',
            '/calculator',
            '/contract',
            '/addresses',
            '/courier',
          ];
          if (customerOnlyPrefixes.any((prefix) =>
              state.matchedLocation == prefix ||
              state.matchedLocation.startsWith('$prefix/'))) {
            return '/ops/hub';
          }
        }
        if (authCubit.state.isCustomer &&
            (state.matchedLocation.startsWith('/ops') ||
                state.matchedLocation.startsWith('/courier'))) {
          return '/dashboard';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashVideoView(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginView(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupView(),
      ),
      GoRoute(
        path: '/force-update',
        builder: (context, state) {
          if (state.extra is AppUpdateResult) {
            final res = state.extra as AppUpdateResult;
            return ForceUpdateView(
              config: res.config,
              currentVersion: res.currentVersion,
            );
          }
          final config = state.extra is UpdateConfig ? state.extra as UpdateConfig : null;
          return ForceUpdateView(config: config);
        },
      ),

      // Customer Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainScaffold(
            navigationShell: navigationShell,
            isEmployee: false,
          );
        },
        branches: [
          // Branch 0: Dashboard
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const DashboardView(),
              ),
            ],
          ),

          // Branch 1: Shipments List
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/shipments',
                builder: (context, state) => const ShipmentsListView(),
              ),
            ],
          ),

          // Branch 2: Create Shipment
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/new-shipment',
                builder: (context, state) => const NewShipmentWizardView(),
              ),
            ],
          ),

          // Branch 3: Tracking
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tracking',
                builder: (context, state) {
                  final number = state.uri.queryParameters['number'];
                  return TrackingView(initialTracking: number);
                },
              ),
            ],
          ),

          // Branch 4: Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsView(),
              ),
            ],
          ),
        ],
      ),

      // Operations / Employee Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainScaffold(
            navigationShell: navigationShell,
            isEmployee: true,
          );
        },
        branches: [
          // Branch 0: Operations Hub
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ops/hub',
                builder: (context, state) => const OperationsHubView(),
              ),
            ],
          ),

          // Branch 1: Receiving & Packaging
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ops/receive',
                builder: (context, state) => const ReceivingView(),
              ),
            ],
          ),

          // Branch 2: Transport Trips & Consolidation
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ops/trips',
                builder: (context, state) => const TripsListView(),
              ),
            ],
          ),

          // Branch 3: Direct Handover / Customer Delivery
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ops/deliver',
                builder: (context, state) => const BranchDeliveryView(),
              ),
            ],
          ),

          // Branch 4: Operations Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ops/settings',
                builder: (context, state) => const SettingsView(),
              ),
            ],
          ),
        ],
      ),

      // Courier Mode Shell (3 Tabs: My Deliveries, First-Mile Pickup, Custody & Commissions)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return CourierScaffold(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: My Deliveries (شحناتي للتوصيل)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/courier/deliveries',
                builder: (context, state) => const CourierDeliveriesView(),
              ),
            ],
          ),

          // Branch 1: First-Mile Pickup (استلام من التجار)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/courier/pickup',
                builder: (context, state) => const ReceivingView(),
              ),
            ],
          ),

          // Branch 2: Custody & Commissions (عهدتي وعمولاتي)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/courier/finance',
                builder: (context, state) => const CustodyView(isCourierShell: true),
              ),
            ],
          ),
        ],
      ),

      // Operations Detail Screens
      GoRoute(
        path: '/ops/trips/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final idStr = state.pathParameters['id'] ?? '0';
          final tripId = int.tryParse(idStr) ?? 0;
          return TripDetailsView(tripId: tripId);
        },
      ),
      GoRoute(
        path: '/ops/lookup',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final q = state.uri.queryParameters['q'];
          return ShipmentLookupView(initialQuery: q);
        },
      ),
      GoRoute(
        path: '/ops/my-deliveries',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const CourierDeliveriesView(
          assignedToMe: true,
          showAppBar: true,
        ),
      ),
      GoRoute(
        path: '/ops/custody',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final colId = int.tryParse(state.uri.queryParameters['collection_id'] ?? '');
          final tracking = state.uri.queryParameters['tracking'];
          final autoResubmit = state.uri.queryParameters['action'] == 'resubmit';
          return CustodyView(
            initialCollectionId: colId,
            initialTrackingNumber: tracking,
            autoOpenResubmit: autoResubmit,
          );
        },
      ),
      GoRoute(
        path: '/ops/shipments',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('استعراض الشحنات'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              onPressed: () => context.pop(),
            ),
          ),
          body: const ShipmentsListView(),
        ),
      ),
      GoRoute(
        path: '/ops/new-shipment',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('إنشاء شحنة جديدة'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
              onPressed: () => context.pop(),
            ),
          ),
          body: const NewShipmentWizardView(),
        ),
      ),

      // Customer Detail and Secondary Screens
      GoRoute(
        path: '/shipments/import',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ImportShipmentWizardView(),
      ),
      GoRoute(
        path: '/shipments/consolidate',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ConsolidateShipmentsView(),
      ),
      GoRoute(
        path: '/shipment-details/:name',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final rawName = state.pathParameters['name'] ?? '';
          final name = Uri.decodeComponent(rawName);
          return ShipmentDetailsView(key: ValueKey(name), trackingOrName: name);
        },
      ),
      GoRoute(
        path: '/shipments/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final rawId = state.pathParameters['id'] ?? '';
          final id = Uri.decodeComponent(rawId);
          return ShipmentDetailsView(key: ValueKey(id), trackingOrName: id);
        },
      ),
      GoRoute(
        path: '/calculator',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CalculatorView(),
      ),
      GoRoute(
        path: '/contract',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ContractView(),
      ),
      GoRoute(
        path: '/addresses',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AddressesView(),
      ),
    ],
  );
}
