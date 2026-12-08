@extends('admin.layouts.app')

@section('content')
    <div class="body-wrapper">
        <div class="bodywrapper__inner">
            <div class="d-flex mb-30 flex-wrap gap-3 justify-content-between align-items-center">
                <div>
                    <h6 class="page-title mb-1">{{ $pageTitle }}</h6>
                    <small class="text-muted">{{ $agent->name }} ({{ $agent->username }})</small>
                </div>
                <a href="{{ route('manage.settings.app-permissions.index') }}" class="btn btn-sm btn-outline--primary">
                    <i class="las la-arrow-left"></i> Back to App Permissions
                </a>
            </div>

            <div class="row justify-content-center">
                <div class="col-lg-12">
                    <div class="card b-radius--10">
                        <div class="card-body">
                            @if ($errors->any())
                                <div class="alert alert-danger">
                                    <ul class="mb-0">
                                        @foreach ($errors->all() as $error)
                                            <li>{{ $error }}</li>
                                        @endforeach
                                    </ul>
                                </div>
                            @endif

                            <div class="alert alert-info">
                                This staff member will only see in the mobile app the features that are checked here. Unchecked features are hidden in the app and blocked by the staff API. Website permissions are not changed from this page.
                            </div>

                            <form action="{{ route('manage.settings.app-permissions.update', $agent) }}" method="POST">
                                @csrf
                                @method('PUT')

                                @foreach ($groupedAbilities as $group => $abilities)
                                    <div class="card mb-4 border">
                                        <div class="card-header bg-light text-dark">
                                            <strong>{{ $group }}</strong>
                                        </div>
                                        <div class="card-body">
                                            <div class="table-responsive">
                                                <table class="table table-bordered align-middle mb-0">
                                                    <thead>
                                                        <tr>
                                                            <th style="min-width: 320px;">App Feature</th>
                                                            <th style="width: 180px;">Allowed</th>
                                                        </tr>
                                                    </thead>
                                                    <tbody>
                                                        @foreach ($abilities as $ability => $definition)
                                                            <tr>
                                                                <td>
                                                                    <div><strong>{{ $definition['label'] }}</strong></div>
                                                                    <small
                                                                        class="text-muted">{{ $definition['description'] }}</small>
                                                                    <div><code>{{ $ability }}</code></div>
                                                                </td>
                                                                <td class="text-center">
                                                                    <div class="form-check d-inline-block">
                                                                        <input class="form-check-input" type="checkbox"
                                                                            name="permissions[]"
                                                                            value="{{ $ability }}"
                                                                            id="permission-{{ \Illuminate\Support\Str::slug($ability) }}"
                                                                            {{ in_array($ability, old('permissions', $selectedPermissions), true) ? 'checked' : '' }}>
                                                                    </div>
                                                                </td>
                                                            </tr>
                                                        @endforeach
                                                    </tbody>
                                                </table>
                                            </div>
                                        </div>
                                    </div>
                                @endforeach

                                <div class="text-end">
                                    <button type="submit" class="btn btn--primary">
                                        <i class="las la-save"></i> Save App Permissions
                                    </button>
                                </div>
                            </form>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
@endsection
