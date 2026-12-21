<?php

// SPDX-License-Identifier: BSD-2-Clause
// Copyright (C) 2026 Igor Toledo

namespace OPNsense\DnscryptStatus\Api;

use OPNsense\Base\ApiControllerBase;
use OPNsense\Core\Backend;

class ServiceController extends ApiControllerBase
{
    public function treeAction()
    {
        $data = json_decode((new Backend())->configdRun('dnscryptstatus status') ?? '', true);
        return is_array($data) ? $data : ['status' => 'failed'];
    }
}
