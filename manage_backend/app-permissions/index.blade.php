@extends('admin.layouts.app')

@section('content')
    <div class="body-wrapper">
        <div class="bodywrapper__inner">
            <div class="d-flex mb-30 flex-wrap gap-3 justify-content-between align-items-center">
                <div>
                    <h6 class="page-title mb-1">{{ $pageTitle }}</h6>
                    <small class="text-muted">Pick a staff member, then tick the app features they get. Staff only see in the app what is checked here.</small>
                </div>
            </div>

            <div class="row justify-content-center">
                <div class="col-lg-12">
                    <div class="card b-radius--10">
                        <div class="card-body">
                            @if (session('notify'))
                                <div class="alert alert-success">{{ session('notify') }}</div>
                            @endif

                            <div class="alert alert-info">
                                App permissions are stored with the agent's other permissions and enforced by the staff API — a feature that is unchecked here is hidden in the app and returns an error if called directly. Website permissions are managed from the Agents page and are not changed here.
                            </div>

                            <div class="table-responsive">
                                <table class="table table-bordered align-middle mb-0">
                                    <thead>
                                        <tr>
                                            <th>Staff</th>
                                            <th>Username</th>
                                            <th>Role</th>
                                            <th>Status</th>
                                            <th>App features allowed</th>
                                            <th>Action</th>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        @forelse ($agents as $agent)
                                            <tr>
                                                <td><strong>{{ $agent->name }}</strong></td>
                                                <td>{{ $agent->username }}</td>
                                                <td>{{ $agent->role }}</td>
                                                <td>{{ $agent->status }}</td>
                                                <td>{{ $agent->app_permission_count }} / {{ $appAbilityCount }}</td>
                                                <td>
                                                    <a href="{{ route('manage.settings.app-permissions.edit', $agent) }}" class="btn btn-sm btn--primary">
                                                        <i class="las la-mobile"></i> App Permissions
                                                    </a>
                                                </td>
                                            </tr>
                                        @empty
                                            <tr>
                                                <td colspan="6" class="text-center text-muted">No staff members found.</td>
                                            </tr>
                                        @endforelse
                                    </tbody>
                                </table>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
@endsection
